//
//  ProfileImageService.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 16/12/2026.
//

import Foundation
import FirebaseAuth
import FirebaseStorage

enum ProfileImageError: LocalizedError {
    case invalidImageReference
    case noAuthenticatedUser
    case accountMismatch
    case invalidImageSize

    var errorDescription: String? {

        switch self {

        case .noAuthenticatedUser:
            return "No authenticated user was found."

        case .accountMismatch:
            return "The authenticated account has changed."

        case .invalidImageSize:
            return "The image exceeds the maximum allowed size."
        case .invalidImageReference:

            return "The profile picture reference is invalid."

        }

    }

}

@MainActor
final class ProfileImageService {

    private let storage = Storage.storage()

    // Upload or replace the current user's profile picture.

    func uploadProfileImage(
        _ imageData: Data
    ) async throws -> String {

        let uid = try authenticatedUID()

        guard !imageData.isEmpty,
              imageData.count <= ImageProcessor.maximumFileSize else {

            throw ProfileImageError.invalidImageSize

        }

        let reference = imageReference(uid: uid)

        let metadata = StorageMetadata()

        metadata.contentType = "image/jpeg"

        // Upload the compressed JPEG.

        _ = try await reference.putDataAsync(
            imageData,
            metadata: metadata
        )

        try verifyCurrentUser(uid)

        // Retrieve the image download URL.

        let downloadURL = try await reference.downloadURL()

        try verifyCurrentUser(uid)

        return downloadURL.absoluteString

    }
    
    // Upload a new profile picture without overwriting existing images.

    func uploadVersionedProfileImage(
        _ imageData: Data,
        expectedUID: String
    ) async throws -> String {

        // Ensure the operation belongs to the expected account.

        try verifyCurrentUser(expectedUID)

        guard !imageData.isEmpty,
              imageData.count <= ImageProcessor.maximumFileSize else {

            throw ProfileImageError.invalidImageSize

        }

        // Generate a unique filename for this photograph.

        let fileName = "avatar-\(UUID().uuidString).jpg"

        let reference = storage.reference()
            .child("profileImages")
            .child(expectedUID)
            .child(fileName)

        let metadata = StorageMetadata()

        metadata.contentType = "image/jpeg"

        // Upload the new photograph independently of the existing one.

        _ = try await reference.putDataAsync(
            imageData,
            metadata: metadata
        )

        try verifyCurrentUser(expectedUID)

        // Retrieve the download URL for Firestore.

        let downloadURL = try await reference.downloadURL()

        try verifyCurrentUser(expectedUID)

        return downloadURL.absoluteString

    }

    // Delete the current user's profile picture

    func deleteProfileImage() async throws {

        let uid = try authenticatedUID()

        let reference = imageReference(uid: uid)

        do {

            try await reference.delete()

        } catch {

            let nsError = error as NSError

            // A missing image is not a deletion failure.

            if nsError.domain == StorageErrorDomain,
               nsError.code == StorageErrorCode.objectNotFound.rawValue {

                return

            }

            throw error

        }

        try verifyCurrentUser(uid)

    }
    
    // Delete a specific profile picture using its download URL.

    func deleteProfileImage(
        at imageURL: String,
        expectedUID: String
    ) async throws {

        try verifyCurrentUser(expectedUID)

        // Validate that the URL belongs to Firebase Storage.

        guard let url = URL(string: imageURL),
              url.scheme == "https",
              url.host == "firebasestorage.googleapis.com" else {

            throw ProfileImageError.invalidImageReference

        }

        let reference = storage.reference(
            forURL: imageURL
        )

        let expectedPrefix = "profileImages/\(expectedUID)/"

        // Ensure the reference belongs to this Firebase bucket
        // and the expected authenticated account.

        guard reference.bucket == storage.reference().bucket,
              reference.fullPath.hasPrefix(expectedPrefix) else {

            throw ProfileImageError.invalidImageReference

        }

        let fileName = String(
            reference.fullPath.dropFirst(expectedPrefix.count)
        )

        // Only permit deletion of supported profile picture files.

        let isLegacyImage = fileName == "avatar.jpg"

        let isVersionedImage = fileName.range(
            of: "^avatar-[a-fA-F0-9-]{36}[.]jpg$",
            options: .regularExpression
        ) != nil

        guard isLegacyImage || isVersionedImage else {

            throw ProfileImageError.invalidImageReference

        }

        do {

            try await reference.delete()

        } catch {

            let nsError = error as NSError

            // Treat an already deleted image as a successful operation.

            if nsError.domain == StorageErrorDomain,
               nsError.code == StorageErrorCode.objectNotFound.rawValue {

                try verifyCurrentUser(expectedUID)

                return

            }

            throw error

        }

        try verifyCurrentUser(expectedUID)

    }
    
    // Delete all profile pictures associated with an account.

    func deleteAllProfileImages(
        expectedUID: String
    ) async throws {

        try verifyCurrentUser(expectedUID)

        let directory = storage.reference()
            .child("profileImages")
            .child(expectedUID)

        // Retrieve all photographs belonging to this account.

        let result = try await directory.listAll()

        try verifyCurrentUser(expectedUID)

        // Delete each photograph individually.

        for reference in result.items {

            try verifyCurrentUser(expectedUID)

            do {

                try await reference.delete()

            } catch {

                let nsError = error as NSError

                // Continue if the photograph has already been deleted.

                if nsError.domain == StorageErrorDomain,
                   nsError.code == StorageErrorCode.objectNotFound.rawValue {

                    continue

                }

                throw error

            }

        }

        try verifyCurrentUser(expectedUID)

    }

    // Construct the user's unique storage path.

    private func imageReference(
        uid: String
    ) -> StorageReference {

        storage.reference()
            .child("profileImages")
            .child(uid)
            .child("avatar.jpg")

    }

    // Retrieve the authenticated user's UID.

    private func authenticatedUID() throws -> String {

        guard let uid = Auth.auth().currentUser?.uid else {

            throw ProfileImageError.noAuthenticatedUser

        }

        return uid

    }

    // Ensure the authenticated account has not changed.

    private func verifyCurrentUser(
        _ uid: String
    ) throws {

        guard Auth.auth().currentUser?.uid == uid else {

            throw ProfileImageError.accountMismatch

        }

    }

}
