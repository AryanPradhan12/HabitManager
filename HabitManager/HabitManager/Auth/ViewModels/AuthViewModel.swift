//
//  AuthViewModel.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//


import Foundation
import Combine
import UIKit
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import GoogleSignIn
import AuthenticationServices

@MainActor
final class AuthViewModel: ObservableObject {

    //Published Properties

    @Published private(set) var userSession: FirebaseAuth.User?
    @Published private(set) var currentUser: AppUser?
    @Published private(set) var isLoading = true
    @Published private(set) var isSigningIn = false
    @Published private(set) var hasPendingDeletion = false
    @Published private(set) var isDeletingAccount = false
    @Published var errorMessage = ""
    //Private Properties
    private var currentNonce: String?
    private var authHandle: AuthStateDidChangeListenerHandle?
    private var sessionVersion = 0
    private let deletionRecoveryService = AccountDeletionRecoveryService()
    private let accountDeletionService = AccountDeletionService()
    //Initialisation

    init() {

        authHandle = Auth.auth().addStateDidChangeListener {
            [weak self] _, _ in

            Task { @MainActor in
                await self?.refreshSession()
            }

        }

    }

    // Session Management

    private func refreshSession() async {

        guard !isDeletingAccount else {

            return

        }

        sessionVersion += 1

        let version = sessionVersion

        let session = Auth.auth().currentUser

        userSession = session
        currentUser = nil
        hasPendingDeletion = false
        isLoading = true
        errorMessage = ""

        guard let session else {

            isLoading = false

            return

        }

        do {

            // Check for an unfinished account deletion before
            // loading or recreating the private user document.

            let pendingDeletion = try await deletionRecoveryService
                .hasPendingDeletion(uid: session.uid)

            guard version == sessionVersion,
                  Auth.auth().currentUser?.uid == session.uid else {

                return

            }

            if pendingDeletion {

                hasPendingDeletion = true
                isLoading = false

                return

            }

            // Only load the profile if no deletion is pending.

            let profile = try await loadOrCreateUser(session)

            guard version == sessionVersion,
                  Auth.auth().currentUser?.uid == session.uid else {

                return

            }

            currentUser = profile
            errorMessage = ""
            isLoading = false

        } catch {

            guard version == sessionVersion,
                  Auth.auth().currentUser?.uid == session.uid else {

                return

            }

            // Do not recreate a profile when the deletion
            // status cannot be verified.

            errorMessage = error.localizedDescription
            isLoading = false

        }

    }
    
    // Google Account Deletion

    func deleteGoogleAccount() async throws {

        guard !isDeletingAccount else {

            return

        }

        isDeletingAccount = true

        sessionVersion += 1

        defer {

            isDeletingAccount = false

        }

        do {

            try await accountDeletionService
                .deleteGoogleAccount()

            completeAccountDeletion()

        } catch {

            let originalError = error

            // Refresh the session to detect whether a persistent
            // deletion request was created before the failure.

            isDeletingAccount = false

            await refreshSession()

            errorMessage = originalError.localizedDescription

            throw originalError

        }

    }

    // Apple Account Deletion

    func deleteAppleAccount(
        authorization: ASAuthorization,
        nonce: String
    ) async throws {

        guard !isDeletingAccount else {

            return

        }

        isDeletingAccount = true

        sessionVersion += 1

        defer {

            isDeletingAccount = false

        }

        do {

            try await accountDeletionService.deleteAppleAccount(
                authorization: authorization,
                nonce: nonce
            )

            completeAccountDeletion()

        } catch {

            let originalError = error

            // Detect whether account deletion was interrupted
            // after its persistent record was created.

            isDeletingAccount = false

            await refreshSession()

            errorMessage = originalError.localizedDescription

            throw originalError

        }

    }

    // Complete Account Deletion

    private func completeAccountDeletion() {

        GIDSignIn.sharedInstance.signOut()

        sessionVersion += 1

        currentUser = nil
        userSession = nil
        currentNonce = nil

        hasPendingDeletion = false

        errorMessage = ""

        isSigningIn = false
        isLoading = false

    }



    //Google Sign-In

    func signInWithGoogle() async {

        guard !isSigningIn else { return }

        errorMessage = ""
        isSigningIn = true

        defer {
            isSigningIn = false
        }

        guard let clientID =
                FirebaseApp.app()?.options.clientID else {

            errorMessage = "Firebase client ID is missing."
            return

        }

        guard let viewController =
                presentingViewController() else {

            errorMessage = "Unable to display Google Sign-In."
            return

        }

        let configuration = GIDConfiguration(
            clientID: clientID
        )

        GIDSignIn.sharedInstance.configuration =
            configuration

        do {

            let result = try await GIDSignIn.sharedInstance
                .signIn(withPresenting: viewController)

            guard let idToken =
                    result.user.idToken?.tokenString else {

                errorMessage = "Google identity token is missing."
                return

            }

            let accessToken =
                result.user.accessToken.tokenString

            let credential = GoogleAuthProvider.credential(
                withIDToken: idToken,
                accessToken: accessToken
            )

            _ = try await Auth.auth().signIn(
                with: credential
            )

        } catch {

            errorMessage = error.localizedDescription

        }

    }

    //Apple Sign-In Request

    func configureAppleRequest(
        _ request: ASAuthorizationAppleIDRequest
    ) {

        errorMessage = ""
        isSigningIn = true

        let nonce = NonceGenerator.randomNonceString()

        currentNonce = nonce

        request.requestedScopes = [
            .fullName,
            .email
        ]

        request.nonce = NonceGenerator.sha256(nonce)

    }

    //Apple Sign-In Response

    func handleAppleSignIn(
        _ result: Result<ASAuthorization, Error>
    ) async {

        defer {

            isSigningIn = false
            currentNonce = nil

        }

        switch result {

        case .success(let authorization):

            guard let appleCredential =
                authorization.credential
                as? ASAuthorizationAppleIDCredential else {

                errorMessage = "Invalid Apple credential."
                return

            }

            guard let nonce = currentNonce else {

                errorMessage = "Missing authentication nonce."
                return

            }

            guard let tokenData = appleCredential.identityToken,
                  let tokenString = String(
                    data: tokenData,
                    encoding: .utf8
                  ) else {

                errorMessage = "Apple identity token is missing."
                return

            }

            let credential = OAuthProvider.appleCredential(
                withIDToken: tokenString,
                rawNonce: nonce,
                fullName: appleCredential.fullName
            )

            do {

                _ = try await Auth.auth().signIn(
                    with: credential
                )

            } catch {

                errorMessage = error.localizedDescription

            }

        case .failure(let error):

            if let authorizationError =
                error as? ASAuthorizationError,
               authorizationError.code == .canceled {

                return

            }

            errorMessage = error.localizedDescription

        }

    }

    //Firestore User Profile

    private func loadOrCreateUser(
        _ user: FirebaseAuth.User
    ) async throws -> AppUser {

        let document = Firestore.firestore()
            .collection("users")
            .document(user.uid)

        let snapshot = try await document.getDocument()

        //Retrieve existing user

        if snapshot.exists {

            return try snapshot.data(as: AppUser.self)

        }

        //Create new user

        let newUser = AppUser(
            id: user.uid,
            name: user.displayName ?? "HabitManager User",
            email: user.email,
            photoURL: user.photoURL?.absoluteString,
            createdAt: user.metadata.creationDate ?? Date(),
            isProfileComplete: false
        )

        let data = try Firestore.Encoder().encode(newUser)

        do {

            try await document.setData(data)

        } catch {

            //Check whether another device has already
            //Created the profile.

            let existing = try await document.getDocument(
                source: .server
            )

            if existing.exists {

                return try existing.data(as: AppUser.self)

            }

            throw error

        }

        return newUser

    }

    //Retry Profile Loading

    func retryProfile() async {

        errorMessage = ""

        await refreshSession()

    }

    //Logout

    func logout() {
        guard !isDeletingAccount else { return }
        do {

            try Auth.auth().signOut()

            GIDSignIn.sharedInstance.signOut()

            sessionVersion += 1

            currentUser = nil
            userSession = nil
            hasPendingDeletion = false
            errorMessage = ""
            isLoading = false

        } catch {

            errorMessage = error.localizedDescription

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

