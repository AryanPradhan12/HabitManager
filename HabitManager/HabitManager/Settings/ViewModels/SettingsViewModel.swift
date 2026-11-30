//
//  SettingsViewModel.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//


import Foundation
import Combine
import AuthenticationServices
import FirebaseAuth

@MainActor
final class SettingsViewModel: ObservableObject {

    //Published Properties

    @Published var showDeleteConfirmation = false

    @Published private(set) var deletionConfirmed = false

    @Published private(set) var isDeleting = false

    @Published var errorMessage = ""

    //Private Properties

    private var deletionNonce: String?

    //Authentication Provider

    var authenticationProvider: String? {

        Auth.auth().currentUser?
            .providerData
            .first?
            .providerID

    }

    //Confirm Account Deletion

    func confirmDeletion() {

        errorMessage = ""
        deletionConfirmed = true

    }

    //Google Account Deletion

    func deleteGoogleAccount(

        auth: AuthViewModel

    ) async {

        guard deletionConfirmed,
              !isDeleting else { return }

        isDeleting = true
        errorMessage = ""

        defer {

            isDeleting = false
            deletionConfirmed = false

        }

        do {

            try await auth.deleteGoogleAccount()

        } catch {

            errorMessage = error.localizedDescription

        }

    }

    //Prepare Apple Deletion Request

    func configureAppleDeletionRequest(
        _ request: ASAuthorizationAppleIDRequest
    ) {

        guard deletionConfirmed else { return }

        let nonce = NonceGenerator.randomNonceString()

        deletionNonce = nonce

        request.requestedScopes = [
            .fullName,
            .email
        ]

        request.nonce = NonceGenerator.sha256(nonce)

    }

    //Process Apple Deletion Request

    func handleAppleDeletion(

        _ result: Result<ASAuthorization, Error>,

        auth: AuthViewModel

    ) async {

        defer {

            isDeleting = false
            deletionConfirmed = false
            deletionNonce = nil

        }

        guard deletionConfirmed else { return }
        
        isDeleting = true
        errorMessage = ""

        switch result {

        case .success(let authorization):

            guard let nonce = deletionNonce else {

                errorMessage = "Authentication nonce is missing."

                return

            }

            do {

                try await auth.deleteAppleAccount(

                    authorization: authorization,

                    nonce: nonce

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

}

