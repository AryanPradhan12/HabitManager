//
//  ProfileService.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//


import Foundation
import FirebaseAuth
import FirebaseFirestore

//Profile Errors

enum ProfileError: LocalizedError {
    case accountMismatch
    case noAuthenticatedUser
    case invalidUsername(String)
    case usernameTaken
    case invalidName
    case invalidBio
    case accountNotFound
    case profileNotFound
    case profileAlreadyExists
    case invalidUsernameReservation

    var errorDescription: String? {

        switch self {
        case .accountMismatch:

            return "The authenticated account has changed."

        case .noAuthenticatedUser:
            return "No authenticated user was found."

        case .invalidUsername(let message):
            return message

        case .usernameTaken:
            return "This username is already taken."

        case .invalidName:
            return "Your name must contain between 1 and 50 characters."

        case .invalidBio:
            return "Your bio cannot exceed 150 characters."

        case .accountNotFound:
            return "Your account could not be found."

        case .profileNotFound:
            return "Your profile could not be found."

        case .profileAlreadyExists:
            return "Your profile has already been created."

        case .invalidUsernameReservation:
            return "Your username reservation is inconsistent."

        }

    }

}

//Profile Service

@MainActor
final class ProfileService {

    private let db = Firestore.firestore()

    //Username Availability

    func isUsernameAvailable(
        _ username: String
    ) async throws -> Bool {

        let uid = try authenticatedUID()

        let username = UsernameValidator.normalise(username)

        if let error = UsernameValidator.validate(username) {
            throw ProfileError.invalidUsername(error)
        }

        let snapshot = try await db
            .collection("usernames")
            .document(username)
            .getDocument(source: .server)

        //An unclaimed username is available.

        if !snapshot.exists {
            return true
        }

        //The user may retain their existing username.

        return snapshot.data()?["uid"] as? String == uid

    }

    // Retrieve a profile from Firestore.

    func fetchProfile(
        uid: String,
        serverOnly: Bool = false
    ) async throws -> UserProfile {

        let reference = db
            .collection("profiles")
            .document(uid)

        let snapshot: DocumentSnapshot

        // Recovery operations must retrieve confirmed server data.

        if serverOnly {

            snapshot = try await reference.getDocument(
                source: .server
            )

        } else {

            snapshot = try await reference.getDocument()

        }

        guard snapshot.exists else {

            throw ProfileError.profileNotFound

        }

        return try snapshot.data(as: UserProfile.self)

    }


    //Create Profile

    func createProfile(
        name: String,
        username: String,
        bio: String,
        profileImageURL: String? = nil,
        expectedUID: String? = nil
    ) async throws {

        let uid = try authenticatedUID()

        if let expectedUID, uid != expectedUID {
            
            throw ProfileError.accountMismatch
        }

        let name = name.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        let username = UsernameValidator.normalise(username)

        let bio = bio.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        try validateProfileInput(
            name: name,
            username: username,
            bio: bio
        )

        let userRef = db
            .collection("users")
            .document(uid)

        let profileRef = db
            .collection("profiles")
            .document(uid)

        let usernameRef = db
            .collection("usernames")
            .document(username)

        let now = Date()

        let profile = UserProfile(
            id: uid,
            name: name,
            username: username,
            bio: bio,
            profileImageURL: profileImageURL,
            createdAt: now,
            updatedAt: now
        )

        let profileData = try Firestore.Encoder()
            .encode(profile)

        //Atomically create the profile,
        //Reserve the username and complete onboarding.

        _ = try await db.runTransaction {
            transaction, errorPointer in

            do {

                //All reads must occur before writes.

                let userSnapshot = try transaction
                    .getDocument(userRef)

                let profileSnapshot = try transaction
                    .getDocument(profileRef)

                let usernameSnapshot = try transaction
                    .getDocument(usernameRef)

                guard userSnapshot.exists else {
                    throw ProfileError.accountNotFound
                }

                guard !profileSnapshot.exists else {
                    throw ProfileError.profileAlreadyExists
                }

                guard !usernameSnapshot.exists else {
                    throw ProfileError.usernameTaken
                }

                //Reserve username.

                transaction.setData(
                    ["uid": uid],
                    forDocument: usernameRef
                )

                //Create public profile.

                transaction.setData(
                    profileData,
                    forDocument: profileRef
                )

                //Complete profile onboarding.

                transaction.updateData(
                    ["isProfileComplete": true],
                    forDocument: userRef
                )

                return nil

            } catch {

                errorPointer?.pointee = error as NSError

                return nil

            }

        }

    }

    //Update Profile
    func updateProfile(
        name: String,
        username: String,
        bio: String,
        profileImageURL: String? = nil,
        shouldUpdateImage: Bool = false,
        expectedUID: String? = nil
    ) async throws {

        let uid = try authenticatedUID()

            if let expectedUID, uid != expectedUID {

                throw ProfileError.accountMismatch

            }

        let name = name.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        let username = UsernameValidator.normalise(username)

        let bio = bio.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        try validateProfileInput(
            name: name,
            username: username,
            bio: bio
        )

        let profileRef = db
            .collection("profiles")
            .document(uid)

        let usernames = db.collection("usernames")

        _ = try await db.runTransaction {
            transaction, errorPointer in

            do {

                let snapshot = try transaction
                    .getDocument(profileRef)

                guard snapshot.exists else {
                    throw ProfileError.profileNotFound
                }

                let existingProfile = try snapshot
                    .data(as: UserProfile.self)

                let oldUsername = existingProfile.username

                let oldUsernameRef = usernames
                    .document(oldUsername)

                let oldReservation = try transaction
                    .getDocument(oldUsernameRef)

                guard oldReservation.data()?["uid"]
                        as? String == uid else {

                    throw ProfileError.invalidUsernameReservation

                }

                //Only change reservations if the
                //Username has actually changed.

                if oldUsername != username {

                    let newUsernameRef = usernames
                        .document(username)

                    let newReservation = try transaction
                        .getDocument(newUsernameRef)

                    guard !newReservation.exists else {
                        throw ProfileError.usernameTaken
                    }

                    //Reserve new username.

                    transaction.setData(
                        ["uid": uid],
                        forDocument: newUsernameRef
                    )

                    //Release old username.

                    transaction.deleteDocument(
                        oldUsernameRef
                    )

                }

                //Update public profile.

                var updatedData: [String: Any] = [
                    "name": name,
                    "username": username,
                    "bio": bio,
                    "updatedAt": FieldValue.serverTimestamp()
                ]

                // Only modify the image field when requested.

                if shouldUpdateImage {

                    if let profileImageURL {

                        updatedData["profileImageURL"] = profileImageURL

                    } else {

                        updatedData["profileImageURL"] = FieldValue.delete()

                    }

                }

                transaction.updateData(
                    updatedData,
                    forDocument: profileRef
                )

                return nil

            } catch {

                errorPointer?.pointee = error as NSError

                return nil

            }

        }

    }

    //Authentication Validation

    private func authenticatedUID() throws -> String {

        guard let uid = Auth.auth().currentUser?.uid else {
            throw ProfileError.noAuthenticatedUser
        }

        return uid

    }

    //Profile Input Validation

    private func validateProfileInput(
        name: String,
        username: String,
        bio: String
    ) throws {

        if let error = UsernameValidator.validate(username) {
            throw ProfileError.invalidUsername(error)
        }

        guard !name.isEmpty, name.count <= 50 else {
            throw ProfileError.invalidName
        }

        guard bio.count <= 150 else {
            throw ProfileError.invalidBio
        }

    }

}

