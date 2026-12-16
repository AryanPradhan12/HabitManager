//
//  ProfileViewModel.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//

import Foundation
import Combine
import FirebaseAuth

@MainActor
final class ProfileViewModel: ObservableObject {

    //Published Properties

    @Published var name = ""
    @Published var username = ""
    @Published var bio = ""
    @Published var selectedImageData: Data?
    @Published var removeExistingImage = false
    @Published private(set) var isUploadingImage = false
    @Published private(set) var profile: UserProfile?
    @Published var isProcessingImage = false

    @Published private(set) var isLoading = false
    @Published private(set) var isSaving = false
    @Published private(set) var isCheckingUsername = false

    @Published private(set) var usernameAvailable: Bool?

    @Published var errorMessage = ""

    //Private Properties

    private let profileService = ProfileService()
    private let profileImageService = ProfileImageService()

    private var usernameCheckVersion = 0
    
    private var pendingImageURL: String?
    private var pendingImageData: Data?
    private var pendingImageUID: String?

    //Computed Properties

    var normalisedUsername: String {
        UsernameValidator.normalise(username)
    }

    var usernameValidationError: String? {
        UsernameValidator.validate(username)
    }

    
    var canSave: Bool {

        let trimmedName = name.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        return !trimmedName.isEmpty
            && trimmedName.count <= 50
            && bio.count <= 150
            && usernameValidationError == nil
            && usernameAvailable == true
            && !isCheckingUsername
            && !isProcessingImage
            && !isUploadingImage
            && !isSaving

    }


    //Prepare Profile Setup

    func prepareProfileSetup(user: AppUser) {

        name = user.name == "HabitManager User"
            ? ""
            : user.name

        username = ""
        bio = ""

        // Reset profile picture state.

        selectedImageData = nil
        removeExistingImage = false
        isUploadingImage = false

        usernameAvailable = nil
        errorMessage = ""
        isProcessingImage = false

    }

    //Username Changed

    func usernameDidChange() {

        usernameCheckVersion += 1

        usernameAvailable = nil
        isCheckingUsername = false
        errorMessage = ""

    }

    //Check Username Availability

    func checkUsernameAvailability() async {

        usernameCheckVersion += 1

        let version = usernameCheckVersion

        usernameAvailable = nil
        errorMessage = ""

        guard usernameValidationError == nil else {
            isCheckingUsername = false
            return
        }

        let requestedUsername = normalisedUsername

        isCheckingUsername = true

        defer {

            if version == usernameCheckVersion {
                isCheckingUsername = false
            }

        }

        do {

            let available = try await profileService
                .isUsernameAvailable(requestedUsername)

            guard version == usernameCheckVersion,
                  requestedUsername == normalisedUsername,
                  !Task.isCancelled else {
                return
            }

            usernameAvailable = available

        } catch {

            guard version == usernameCheckVersion,
                  !Task.isCancelled else {
                return
            }

            errorMessage = error.localizedDescription

        }

    }

    // Create Profile

    func createProfile() async -> Bool {

        guard canSave else {

            return false

        }

        guard let uid = Auth.auth().currentUser?.uid else {

            errorMessage = ProfileError.noAuthenticatedUser
                .localizedDescription

            return false

        }

        isSaving = true
        errorMessage = ""

        defer {

            isSaving = false
            isUploadingImage = false

        }

        // Capture the intended profile details before asynchronous operations.

        let requestedName = name.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        let requestedUsername = normalisedUsername

        let requestedBio = bio.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        let requestedImageData = selectedImageData

        var uploadedImageURL: String?

        var attemptedProfileCreation = false

        do {

            // Upload or reuse the optional profile picture.

            if let imageData = requestedImageData {

                uploadedImageURL = try await uploadOrReuseImage(
                    imageData,
                    uid: uid
                )

            }

            try verifyCurrentUser(uid)

            attemptedProfileCreation = true

            // Create the profile and reserve the username atomically.

            try await profileService.createProfile(
                name: requestedName,
                username: requestedUsername,
                bio: requestedBio,
                profileImageURL: uploadedImageURL,
                expectedUID: uid
            )

            try verifyCurrentUser(uid)

            clearPendingUpload()

            return true

        } catch {

            let originalError = error

            // The transaction may have committed before
            // the application received its response.

            if attemptedProfileCreation {

                do {

                    try verifyCurrentUser(uid)

                    let savedProfile = try await profileService
                        .fetchProfile(
                            uid: uid,
                            serverOnly: true
                        )

                    try verifyCurrentUser(uid)

                    // A profile already exists. The creation
                    // transaction also completed onboarding.

                    profile = savedProfile

                    clearPendingUpload()

                    return true

                } catch {

                    // Preserve the uploaded photograph when
                    // the server state cannot be confirmed.

                    print(
                        "[Profile Recovery] Creation not confirmed:",
                        error.localizedDescription
                    )

                }

            }

            errorMessage = originalError.localizedDescription

            if let profileError = originalError as? ProfileError,
               case .usernameTaken = profileError {

                usernameAvailable = false

            }

            return false

        }

    }

    //Load Profile

    func loadProfile(uid: String) async {

        isLoading = true
        errorMessage = ""

        defer {
            isLoading = false
        }

        do {

            profile = try await profileService
                .fetchProfile(uid: uid)

        } catch {

            errorMessage = error.localizedDescription

        }

    }

    // Prepare Profile Editing

    func prepareProfileEditing(profile: UserProfile) {

        // Retain the original profile information.

        self.profile = profile

        name = profile.name
        username = profile.username
        bio = profile.bio

        // Reset temporary image state.

        selectedImageData = nil
        removeExistingImage = false
        isUploadingImage = false
        isProcessingImage = false

        clearPendingUpload()

        usernameAvailable = true
        errorMessage = ""

    }
    
    // Update Profile
    func updateProfile() async -> Bool {

        guard canSave else {

            return false

        }

        guard let uid = Auth.auth().currentUser?.uid else {

            errorMessage = ProfileError.noAuthenticatedUser
                .localizedDescription

            return false

        }

        isSaving = true
        errorMessage = ""

        defer {

            isSaving = false
            isUploadingImage = false

        }

        // Capture the intended changes before asynchronous operations.

        let requestedName = name.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        let requestedUsername = normalisedUsername

        let requestedBio = bio.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        let requestedImageData = selectedImageData

        let requestedRemoval = removeExistingImage

        var updatedImageURL: String?

        var shouldUpdateImage = false

        var attemptedProfileUpdate = false

        do {

            // Retrieve the current profile directly from the server.

            let existingProfile = try await profileService
                .fetchProfile(
                    uid: uid,
                    serverOnly: true
                )

            try verifyCurrentUser(uid)

            updatedImageURL = existingProfile.profileImageURL

            // Upload a replacement without overwriting the original.

            if let imageData = requestedImageData {

                updatedImageURL = try await uploadOrReuseImage(
                    imageData,
                    uid: uid
                )

                shouldUpdateImage = true

            } else if requestedRemoval {

                updatedImageURL = nil

                shouldUpdateImage = true

            }

            try verifyCurrentUser(uid)

            attemptedProfileUpdate = true

            // Save the profile changes atomically in Firestore.

            try await profileService.updateProfile(
                name: requestedName,
                username: requestedUsername,
                bio: requestedBio,
                profileImageURL: updatedImageURL,
                shouldUpdateImage: shouldUpdateImage,
                expectedUID: uid
            )

            try verifyCurrentUser(uid)

            clearPendingUpload()

            return true

        } catch {

            let originalError = error

            // Check whether the requested changes were
            // committed despite the reported error.

            if attemptedProfileUpdate {

                do {

                    try verifyCurrentUser(uid)

                    let savedProfile = try await profileService
                        .fetchProfile(
                            uid: uid,
                            serverOnly: true
                        )

                    try verifyCurrentUser(uid)

                    let detailsMatch = profileMatches(
                        savedProfile,
                        name: requestedName,
                        username: requestedUsername,
                        bio: requestedBio,
                        imageURL: shouldUpdateImage
                            ? updatedImageURL
                            : savedProfile.profileImageURL
                    )

                    if detailsMatch {

                        profile = savedProfile

                        clearPendingUpload()

                        return true

                    }

                } catch {

                    print(
                        "[Profile Recovery] Update not confirmed:",
                        error.localizedDescription
                    )

                }

            }

            errorMessage = originalError.localizedDescription

            if let profileError = originalError as? ProfileError,
               case .usernameTaken = profileError {

                usernameAvailable = false

            }

            return false

        }

    }

    // Verify that the operation still belongs to the same account.

    private func verifyCurrentUser(
        _ uid: String
    ) throws {

        guard Auth.auth().currentUser?.uid == uid else {

            throw ProfileError.accountMismatch

        }

    }

    // Upload a photograph or reuse a previous successful upload.

    private func uploadOrReuseImage(
        _ imageData: Data,
        uid: String
    ) async throws -> String {

        try verifyCurrentUser(uid)

        if pendingImageData == imageData,
           pendingImageUID == uid,
           let pendingImageURL {

            return pendingImageURL

        }

        isUploadingImage = true

        defer {

            isUploadingImage = false

        }

        let imageURL = try await profileImageService
            .uploadVersionedProfileImage(
                imageData,
                expectedUID: uid
            )

        try verifyCurrentUser(uid)

        pendingImageURL = imageURL
        pendingImageData = imageData
        pendingImageUID = uid

        return imageURL

    }

    // Clear the temporary upload information.

    private func clearPendingUpload() {

        pendingImageURL = nil
        pendingImageData = nil
        pendingImageUID = nil

    }

    // Check whether the server contains the intended profile changes.

    private func profileMatches(
        _ savedProfile: UserProfile,
        name: String,
        username: String,
        bio: String,
        imageURL: String?
    ) -> Bool {

        return savedProfile.name == name
            && savedProfile.username == username
            && savedProfile.bio == bio
            && savedProfile.profileImageURL == imageURL

    }

}
