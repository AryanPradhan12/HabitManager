//
//  AccountDeletionRecoveryView.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 16/12/2026.
//

import SwiftUI
import AuthenticationServices

struct AccountDeletionRecoveryView: View {

    @EnvironmentObject private var auth: AuthViewModel

    @StateObject private var viewModel = SettingsViewModel()

    private var isBusy: Bool {

        viewModel.isDeleting || auth.isDeletingAccount

    }

    var body: some View {

        ScrollView {

            VStack(spacing: 24) {

                header

                informationSection

                authenticationSection

                errorSection

                signOutButton

            }

            .padding(24)
            .frame(maxWidth: 500)
            .frame(maxWidth: .infinity)

        }

        .onAppear {

            // The persistent deletion record confirms
            // that deletion was previously requested.

            viewModel.confirmDeletion()

        }

    }

    // Recovery Screen Header

    private var header: some View {

        VStack(spacing: 16) {

            Image(systemName: "exclamationmark.shield.fill")
                .font(.system(size: 64))
                .foregroundStyle(.orange)

            Text("Account Deletion Pending")
                .font(.title)
                .fontWeight(.bold)
                .multilineTextAlignment(.center)

            Text(
                "Your previous account deletion request "
                + "was not completed."
            )
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)

        }

        .padding(.top, 40)

    }

    // Explain the recovery process.

    private var informationSection: some View {

        VStack(alignment: .leading, spacing: 12) {

            Text("Complete your account deletion")
                .font(.headline)

            Text(
                "Some of your account information may "
                + "already have been permanently deleted."
            )

            Text(
                "Authenticate using your original account "
                + "to complete the remaining deletion steps."
            )

            Text(
                "You cannot continue using this account "
                + "while its deletion is pending."
            )
            .fontWeight(.medium)

        }

        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(
            Color.secondary.opacity(0.08),
            in: RoundedRectangle(cornerRadius: 16)
        )

    }

    // Display the appropriate authentication provider.

    @ViewBuilder
    private var authenticationSection: some View {

        if isBusy {

            VStack(spacing: 12) {

                ProgressView()

                Text("Completing account deletion...")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

            }

        } else {

            switch viewModel.authenticationProvider {

            case "google.com":

                googleDeletionButton

            case "apple.com":

                appleDeletionButton

            default:

                Text("Unsupported authentication provider.")
                    .foregroundStyle(.red)

            }

        }

    }

    // Resume deletion using Google authentication.

    private var googleDeletionButton: some View {

        Button {

            viewModel.confirmDeletion()

            Task {

                await viewModel.deleteGoogleAccount(
                    auth: auth
                )

            }

        } label: {

            HStack {

                Image(systemName: "person.crop.circle")

                Text("Continue with Google")

            }

            .fontWeight(.semibold)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.red)
            .foregroundStyle(.white)
            .clipShape(
                RoundedRectangle(cornerRadius: 12)
            )

        }

        .disabled(isBusy)

    }

    // Resume deletion using Apple authentication.

    private var appleDeletionButton: some View {

        SignInWithAppleButton(
            .continue,
            onRequest: { request in

                viewModel.configureAppleDeletionRequest(
                    request
                )

            },
            onCompletion: { result in

                Task {

                    await viewModel.handleAppleDeletion(
                        result,
                        auth: auth
                    )

                    // Allow another authentication attempt
                    // if the previous operation failed.

                    if auth.hasPendingDeletion {

                        viewModel.confirmDeletion()

                    }

                }

            }
        )

        .signInWithAppleButtonStyle(.black)
        .frame(height: 52)
        .disabled(isBusy)

    }

    // Display errors from either ViewModel.

    @ViewBuilder
    private var errorSection: some View {

        let message = viewModel.errorMessage.isEmpty
            ? auth.errorMessage
            : viewModel.errorMessage

        if !message.isEmpty {

            Text(message)
                .font(.footnote)
                .foregroundStyle(.red)
                .multilineTextAlignment(.center)

        }

    }

    // Allow the user to sign out without cancelling deletion.

    private var signOutButton: some View {

        Button("Sign Out") {

            auth.logout()

        }

        .foregroundStyle(.secondary)
        .disabled(isBusy)

    }

}
