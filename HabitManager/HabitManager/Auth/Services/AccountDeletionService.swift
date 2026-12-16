//
//  AccountDeletionService.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//


import Foundation
import UIKit
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import GoogleSignIn
import AuthenticationServices


//Account Deletion Errors

enum AccountDeletionError: LocalizedError {

    case noAuthenticatedUser
    case unsupportedProvider
    case missingClientID
    case missingViewController
    case missingIdentityToken
    case missingAuthorizationCode
    case invalidAppleCredential
    case missingNonce
    case accountMismatch
    case linkedProvidersUnsupported

    var errorDescription: String? {

        switch self {

        case .noAuthenticatedUser:
            return "No authenticated user was found."

        case .unsupportedProvider:
            return "This authentication provider is not supported."

        case .missingClientID:
            return "Firebase client ID is missing."

        case .missingViewController:
            return "Unable to display authentication."

        case .missingIdentityToken:
            return "Unable to retrieve the identity token."

        case .missingAuthorizationCode:
            return "Unable to retrieve Apple's authorization code."

        case .invalidAppleCredential:
            return "Invalid Apple authentication credential."

        case .missingNonce:
            return "Authentication nonce is missing."

        case .accountMismatch:
            return "Please authenticate using your original account."

        case .linkedProvidersUnsupported:
            return "Deletion for accounts with multiple linked providers is not yet supported."

        }

    }

}

//Account Deletion Service

@MainActor
final class AccountDeletionService {
    private let profileImageService = ProfileImageService()

    private let recoveryService = AccountDeletionRecoveryService()

    //Google Account Deletion

    func deleteGoogleAccount() async throws {

        guard let user = Auth.auth().currentUser else {
            throw AccountDeletionError.noAuthenticatedUser
        }

        try validateProvider(user, providerID: "google.com")

        guard let clientID =
                FirebaseApp.app()?.options.clientID else {

            throw AccountDeletionError.missingClientID

        }

        guard let controller = presentingViewController() else {

            throw AccountDeletionError.missingViewController

        }

        GIDSignIn.sharedInstance.configuration =
            GIDConfiguration(clientID: clientID)

        //Obtain fresh Google credentials.

        let result = try await GIDSignIn.sharedInstance
            .signIn(withPresenting: controller)

        guard let idToken =
                result.user.idToken?.tokenString else {

            throw AccountDeletionError.missingIdentityToken

        }

        let credential = GoogleAuthProvider.credential(

            withIDToken: idToken,

            accessToken: result.user.accessToken.tokenString

        )
       
        // Verify the user's identity.

        _ = try await user.reauthenticate(with: credential)

        try verifyCurrentUser(user.uid)

        // Persist the account deletion request before
        // revoking access or deleting associated data.

        try await recoveryService.markDeletionPending(
            uid: user.uid
        )

        print("[Account Deletion] Pending deletion recorded")

        try verifyCurrentUser(user.uid)

        // Revoke Google access.

        try await GIDSignIn.sharedInstance.disconnect()

        try verifyCurrentUser(user.uid)

        // Delete Storage, Firestore and Authentication data.

        try await deleteUserData(user)


    }

  
       
        //Apple Account Deletion

        func deleteAppleAccount(
            authorization: ASAuthorization,
            nonce: String
        ) async throws {

            guard let user = Auth.auth().currentUser else {
                throw AccountDeletionError.noAuthenticatedUser
            }

            try validateProvider(user, providerID: "apple.com")

            guard let appleCredential =
                authorization.credential
                as? ASAuthorizationAppleIDCredential else {

                throw AccountDeletionError.invalidAppleCredential
            }

            guard let tokenData = appleCredential.identityToken,
                  let tokenString = String(
                    data: tokenData,
                    encoding: .utf8
                  ) else {

                throw AccountDeletionError.missingIdentityToken
            }

            guard let codeData = appleCredential.authorizationCode,
                  let authorizationCode = String(
                    data: codeData,
                    encoding: .utf8
                  ) else {

                throw AccountDeletionError.missingAuthorizationCode
            }

            //Construct a fresh Firebase credential.

            let credential = OAuthProvider.appleCredential(
                withIDToken: tokenString,
                rawNonce: nonce,
                fullName: appleCredential.fullName
            )

            //Reauthentication

            print("[Apple Deletion] Starting reauthentication")

            _ = try await user.reauthenticate(
                with: credential
            )

            
            print("[Apple Deletion] Reauthentication successful")

            try verifyCurrentUser(user.uid)

            // Persist the account deletion request before
            // revoking Apple credentials or deleting user data.

            try await recoveryService.markDeletionPending(
                uid: user.uid
            )

            print("[Apple Deletion] Pending deletion recorded")

            try verifyCurrentUser(user.uid)

            // Credential Revocation


            //Credential Revocation

            print("[Apple Deletion] Starting token revocation")

            do {

                try await Auth.auth().revokeToken(
                    withAuthorizationCode: authorizationCode
                )

            } catch {

                let nsError = error as NSError

                print("[Apple Deletion] Revocation FAILED")
                print("[Apple Deletion] Error domain: \(nsError.domain)")
                print("[Apple Deletion] Error code: \(nsError.code)")
                print("[Apple Deletion] Error: \(nsError.localizedDescription)")

                throw error

            }

            print("[Apple Deletion] Token revocation successful")

            //Account Deletion

            print("[Apple Deletion] Starting user data deletion")

            try await deleteUserData(user)

            print("[Apple Deletion] Account deletion successful")

        }


    

    //Delete User Data

    
    private func deleteUserData(
        _ user: FirebaseAuth.User
    ) async throws {

        let uid = user.uid

        // Verify that the authenticated account has not changed.

        try verifyCurrentUser(uid)

        // Delete the user's profile picture from Firebase Storage.
        // Accounts without a profile picture are also supported.

        print("[Account Deletion] Deleting profile picture")

        try await profileImageService.deleteAllProfileImages(
            expectedUID: uid
        )

        print("[Account Deletion] Profile picture deleted")

        // Verify the authenticated account before deleting Firestore data.

        try verifyCurrentUser(uid)

        let db = Firestore.firestore()

        let userRef = db
            .collection("users")
            .document(uid)

        let profileRef = db
            .collection("profiles")
            .document(uid)

        let usernames = db.collection("usernames")

        // Delete all associated Firestore documents
        // within a single atomic transaction.

        _ = try await db.runTransaction {

            transaction, errorPointer in

            do {

                let profileSnapshot = try transaction
                    .getDocument(profileRef)
                let userSnapshot = try transaction
                    .getDocument(userRef)

                // Check whether the user has completed profile setup.

                if profileSnapshot.exists {

                    let profile = try profileSnapshot
                        .data(as: UserProfile.self)

                    let usernameRef = usernames
                        .document(profile.username)

                    let reservation = try transaction
                        .getDocument(usernameRef)

                    // Only delete a username reservation
                    // belonging to this account.

                    if reservation.exists {

                        guard reservation.data()?["uid"]
                                as? String == uid else {

                            throw ProfileError
                                .invalidUsernameReservation

                        }
                        // Delete the private account document only if it exists.

                        if userSnapshot.exists {

                            transaction.deleteDocument(userRef)

                        }

                    }

                    // Delete the public profile.

                    transaction.deleteDocument(profileRef)

                }

                // Delete the private account document,
                // even if profile onboarding was never completed.

                transaction.deleteDocument(userRef)

                return nil

            } catch {

                // Abort the transaction if an operation fails.

                errorPointer?.pointee = error as NSError

                return nil

            }

        }

        print("[Account Deletion] Firestore data deleted")

        // Verify the authenticated account before deleting it.

        try verifyCurrentUser(uid)

        // Delete the Firebase Authentication account.

        try await user.delete()

        print("[Account Deletion] Firebase account deleted")

    }

    //Provider Validation

    private func validateProvider(

        _ user: FirebaseAuth.User,

        providerID: String

    ) throws {

        let providers = Set(
            user.providerData.map { $0.providerID }
        )

        guard providers.count == 1 else {

            throw AccountDeletionError.linkedProvidersUnsupported

        }

        guard providers.contains(providerID) else {

            throw AccountDeletionError.unsupportedProvider

        }

    }

    //Session Validation

    private func verifyCurrentUser(

        _ uid: String

    ) throws {

        guard Auth.auth().currentUser?.uid == uid else {

            throw AccountDeletionError.accountMismatch

        }

    }

    //Presenting View Controller

    private func presentingViewController()
        -> UIViewController? {

        let windowScene = UIApplication.shared
            .connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first {
                $0.activationState == .foregroundActive
            }

        guard var controller = windowScene?
            .windows
            .first(where: { $0.isKeyWindow })?
            .rootViewController else {

            return nil

        }

        while let presented =
                controller.presentedViewController {

            controller = presented

        }

        return controller

    }

}
