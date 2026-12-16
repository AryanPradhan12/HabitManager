//
//  ProfileViewModel.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//

import Foundation
import Combine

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

    @Published private(set) var isLoading = false
    @Published private(set) var isSaving = false
    @Published private(set) var isCheckingUsername = false

    @Published private(set) var usernameAvailable: Bool?

    @Published var errorMessage = ""

    //Private Properties

    private let profileService = ProfileService()
    private let profileImageService = ProfileImageService()

    private var usernameCheckVersion = 0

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

    //Create Profile
    func createProfile() async -> Bool {

        guard canSave else {
            return false
        }

        isSaving = true
        errorMessage = ""

        defer {

            isSaving = false
            isUploadingImage = false

        }

        var uploadedImageURL: String?

        do {

            // Upload the optional profile picture.

            if let imageData = selectedImageData {

                isUploadingImage = true

                uploadedImageURL = try await profileImageService
                    .uploadProfileImage(imageData)

                isUploadingImage = false

            }

            // Create the profile and reserve the username.

            try await profileService.createProfile(
                name: name,
                username: normalisedUsername,
                bio: bio,
                profileImageURL: uploadedImageURL
            )

            return true

        } catch {

            errorMessage = error.localizedDescription

            usernameAvailable = nil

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

    //Prepare Profile Editing
    func prepareProfileEditing(profile: UserProfile) {

        name = profile.name
        username = profile.username
        bio = profile.bio

        // Reset temporary profile picture state.

        selectedImageData = nil
        removeExistingImage = false
        isUploadingImage = false

        usernameAvailable = true
        errorMessage = ""

    }

    //Update Profile
    func updateProfile() async -> Bool {

        guard canSave else {
            return false
        }

        isSaving = true
        errorMessage = ""

        defer {

            isSaving = false
            isUploadingImage = false

        }

        var updatedImageURL: String?

        var shouldUpdateImage = false

        do {

            // Upload a newly selected profile picture.

            if let imageData = selectedImageData {

                isUploadingImage = true

                updatedImageURL = try await profileImageService
                    .uploadProfileImage(imageData)

                isUploadingImage = false

                shouldUpdateImage = true

            } else if removeExistingImage {

                // Remove the image URL from Firestore.

                shouldUpdateImage = true

            }

            // Update the profile and username reservation.

            try await profileService.updateProfile(
                name: name,
                username: normalisedUsername,
                bio: bio,
                profileImageURL: updatedImageURL,
                shouldUpdateImage: shouldUpdateImage
            )

            // Delete the stored photograph after Firestore
            // has successfully removed its reference.

            if removeExistingImage && selectedImageData == nil {

                try await profileImageService
                    .deleteProfileImage()

            }

            return true

        } catch {

            errorMessage = error.localizedDescription

            usernameAvailable = nil

            return false

        }

    }


}
