//
//  DeleteAccountView.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//


import SwiftUI
import AuthenticationServices

struct DeleteAccountView: View {

    @EnvironmentObject var auth: AuthViewModel

    @StateObject private var viewModel =
        SettingsViewModel()

    @Environment(\.colorScheme)
    private var colorScheme

    var body: some View {

        ScrollView {

            VStack(spacing: 24) {

                //Warning Icon

                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 65))
                    .foregroundStyle(.red)
                    .padding(.top, 30)

                //Title

                Text("Delete Your Account")
                    .font(.title)
                    .fontWeight(.bold)

                Text(
                    "Deleting your HabitManager account is permanent and cannot be undone."
                )
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

                //Deletion Information

                VStack(alignment: .leading, spacing: 15) {

                    Label(

                        "Your account will be removed.",

                        systemImage: "person.crop.circle.badge.minus"

                    )

                    Label(

                        "Your stored personal data will be deleted.",

                        systemImage: "trash"

                    )

                    Label(

                        "Your authentication provider will be disconnected.",

                        systemImage: "link.badge.plus"

                    )

                    Divider()

                    Text(
                        "Your personal Google or Apple account will not be deleted."
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color.gray.opacity(0.1))
                .clipShape(
                    RoundedRectangle(cornerRadius: 12)
                )

                //Deletion Confirmation

                if !viewModel.deletionConfirmed {

                    Button(role: .destructive) {

                        viewModel.showDeleteConfirmation = true

                    } label: {

                        Text("Delete My Account")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.red)
                            .foregroundStyle(.white)
                            .clipShape(
                                RoundedRectangle(cornerRadius: 12)
                            )

                    }

                } else {

                    //Reauthentication

                    Text("Confirm your identity to continue.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if viewModel.authenticationProvider
                        == "google.com" {

                        Button {

                            Task {

                                await viewModel.deleteGoogleAccount(
                                    auth: auth
                                )

                            }

                        } label: {

                            Text("Verify with Google and Delete")
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.red)
                                .foregroundStyle(.white)
                                .clipShape(
                                    RoundedRectangle(cornerRadius: 12)
                                )

                        }

                    } else if viewModel.authenticationProvider
                                == "apple.com" {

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

                                }

                            }

                        )
                        .signInWithAppleButtonStyle(

                            colorScheme == .dark
                                ? .white
                                : .black

                        )
                        .frame(height: 50)

                    } else {

                        Text("Unsupported authentication provider.")
                            .foregroundStyle(.red)

                    }

                }

                //Loading State

                if viewModel.isDeleting {

                    ProgressView("Deleting account...")

                }

                //Error Message

                if !viewModel.errorMessage.isEmpty {

                    Text(viewModel.errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)

                }

            }
            .padding(24)
            .disabled(viewModel.isDeleting)

        }
        .navigationTitle("Delete Account")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(
            viewModel.isDeleting
        )
        .interactiveDismissDisabled(
            viewModel.isDeleting
        )

        //Confirmation Alert

        .alert(

            "Permanently Delete Account?",

            isPresented: $viewModel.showDeleteConfirmation

        ) {

            Button("Cancel", role: .cancel) {}

            Button("Continue", role: .destructive) {

                viewModel.confirmDeletion()

            }

        } message: {

            Text(
                "Your HabitManager account and associated personal data will be permanently deleted. This action cannot be undone."
            )

        }

    }

}


#Preview {
    DeleteAccountView()
}
