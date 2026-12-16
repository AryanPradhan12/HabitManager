//
//  EditProfileView.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//

import SwiftUI

struct EditProfileView: View {

    @Environment(\.dismiss) private var dismiss

    @StateObject private var viewModel = ProfileViewModel()

    @State private var hasPrepared = false

    let profile: UserProfile

    let onSave: () async -> Void

    var body: some View {

        NavigationStack {

            Form {

                profileImageSection

                nameSection

                usernameSection

                bioSection

                errorSection

            }
            .disabled(viewModel.isSaving)
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {

                ToolbarItem(
                    placement: .cancellationAction
                ) {

                    Button("Cancel") {

                        dismiss()

                    }
                    .disabled(viewModel.isSaving)

                }

                ToolbarItem(
                    placement: .confirmationAction
                ) {

                    saveButton

                }

            }

        }
        .interactiveDismissDisabled(viewModel.isSaving)
        .onAppear {

            guard !hasPrepared else {
                return
            }

            viewModel.prepareProfileEditing(
                profile: profile
            )

            hasPrepared = true

        }
        .onChange(of: viewModel.username) { _, _ in

            viewModel.usernameDidChange()

        }
        .task(id: viewModel.username) {

            guard !viewModel.username.isEmpty,
                  viewModel.usernameValidationError == nil else {
                return
            }

            do {

                //Debounce username availability checks.

                try await Task.sleep(
                    nanoseconds: 500_000_000
                )

                try Task.checkCancellation()

                await viewModel.checkUsernameAvailability()

            } catch {

                //Username changed or task was cancelled.

            }

        }

    }

    
    
    // Profile Picture

    private var profileImageSection: some View {

        Section {

            ProfileImagePicker(
                imageData: $viewModel.selectedImageData,
                removeExistingImage: $viewModel.removeExistingImage,
                existingImageURL: profile.profileImageURL,
                isProcessing: $viewModel.isProcessingImage
            )
            .padding(.vertical, 12)

        }

    }

    
    //Display Name

    private var nameSection: some View {

        Section {

            TextField(
                "Display name",
                text: $viewModel.name
            )
            .textContentType(.name)

        } header: {

            Text("Display Name")

        } footer: {

            Text("\(viewModel.name.count)/50")
                .foregroundStyle(
                    viewModel.name.count > 50
                    ? Color.red
                    : Color.secondary
                )

        }

    }

    // Username

    private var usernameSection: some View {

        Section {

            HStack {

                Text("@")
                    .foregroundStyle(.secondary)

                TextField(
                    "Username",
                    text: $viewModel.username
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textContentType(.username)

                if viewModel.isCheckingUsername {

                    ProgressView()

                } else if viewModel.usernameAvailable == true {

                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)

                } else if viewModel.usernameAvailable == false {

                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.red)

                }

            }

        } header: {

            Text("Username")

        } footer: {

            usernameStatus

        }

    }

    //Username Status

    @ViewBuilder
    private var usernameStatus: some View {

        if let error = viewModel.usernameValidationError {

            Text(error)
                .foregroundStyle(.red)

        } else if viewModel.isCheckingUsername {

            Text("Checking availability...")

        } else if viewModel.usernameAvailable == true {

            Text("Username is available.")
                .foregroundStyle(.green)

        } else if viewModel.usernameAvailable == false {

            Text("This username is already taken.")
                .foregroundStyle(.red)

        } else {

            Button("Check availability") {

                Task {

                    await viewModel.checkUsernameAvailability()

                }

            }

        }

    }

    //Bio

    private var bioSection: some View {

        Section {

            TextField(
                "Tell us about yourself...",
                text: $viewModel.bio,
                axis: .vertical
            )
            .lineLimit(3...6)

        } header: {

            Text("Bio")

        } footer: {

            Text("\(viewModel.bio.count)/150")
                .foregroundStyle(
                    viewModel.bio.count > 150
                    ? Color.red
                    : Color.secondary
                )

        }

    }

    //Error Message

    @ViewBuilder
    private var errorSection: some View {

        if !viewModel.errorMessage.isEmpty {

            Section {

                Text(viewModel.errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)

            }

        }

    }

    //Save Button
    private var saveButton: some View {

        Button {

            Task {

                let success = await viewModel.updateProfile()

                if success {

                    await onSave()

                    dismiss()

                }

            }

        } label: {

            if viewModel.isSaving {

                HStack(spacing: 6) {

                    ProgressView()

                    Text(
                        viewModel.isUploadingImage
                        ? "Uploading..."
                        : "Saving..."
                    )
                    .font(.caption)

                }

            } else {

                Text("Save")
                    .fontWeight(.semibold)

            }

        }
        .disabled(!viewModel.canSave)

    }


}
