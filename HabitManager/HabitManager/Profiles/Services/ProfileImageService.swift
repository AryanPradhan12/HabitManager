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

    // Delete the current user's profile picture.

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
