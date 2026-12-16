//
//  ProfileSetupView.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//

import SwiftUI

struct ProfileSetupView: View {
    @EnvironmentObject private var auth: AuthViewModel

       @StateObject private var viewModel = ProfileViewModel()

       let user: AppUser

       @State private var hasPrepared = false
    @State private var showDeleteAccount = false

       var body: some View {

           NavigationStack {

               ScrollView {

                   VStack(spacing: 24) {

                       header

                       nameSection

                       usernameSection

                       bioSection

                       errorSection

                       continueButton

                       signOutButton

                       deleteAccountButton
                   }
                   .padding(24)

               }
               .scrollDismissesKeyboard(.interactively)

           }
           
           .sheet(isPresented: $showDeleteAccount) {

               NavigationStack {

                   DeleteAccountView()

               }
               .environmentObject(auth)
               .interactiveDismissDisabled(auth.isDeletingAccount)

           }
           .onAppear {

               guard !hasPrepared else {
                   return
               }

               viewModel.prepareProfileSetup(user: user)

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

                   //Wait before checking availability.
                   try await Task.sleep(
                       nanoseconds: 500_000_000
                   )

                   try Task.checkCancellation()

                   await viewModel.checkUsernameAvailability()

               } catch {

                   //The task was cancelled because the username changed
               }

           }

       }
       //Header
       
    private var header: some View {

        VStack(spacing: 12) {

            Text("Create your profile")
                .font(.largeTitle)
                .fontWeight(.bold)
                .multilineTextAlignment(.center)

            Text(
                "Let's personalise your HabitManager experience."
            )
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            
            ProfileImagePicker(
                imageData: $viewModel.selectedImageData,
                removeExistingImage: $viewModel.removeExistingImage,
                existingImageURL: nil,
                isProcessing: $viewModel.isProcessingImage
            )
            .disabled(viewModel.isSaving)
            .padding(.top, 12)


        }
        .padding(.vertical, 20)

    }

       //Name
       private var nameSection: some View {

           VStack(alignment: .leading, spacing: 8) {

               Text("Display name")
                   .font(.headline)

               TextField(
                   "Enter your name",
                   text: $viewModel.name
               )
               .textContentType(.name)
               .padding()
               .background(
                   Color(.secondarySystemBackground)
               )
               .clipShape(
                   RoundedRectangle(cornerRadius: 12)
               )

               Text("\(viewModel.name.count)/50")
                   .font(.caption)
                   .foregroundStyle(
                       viewModel.name.count > 50
                       ? Color.red
                       : Color.secondary
                   )

           }
           .disabled(viewModel.isSaving)

       }
       //Username
       private var usernameSection: some View {

           VStack(alignment: .leading, spacing: 8) {

               Text("Username")
                   .font(.headline)

               HStack {

                   Text("@")
                       .foregroundStyle(.secondary)

                   TextField(
                       "Choose a username",
                       text: $viewModel.username
                   )
                   .textContentType(.username)
                   .textInputAutocapitalization(.never)
                   .autocorrectionDisabled()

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
               .padding()
               .background(
                   Color(.secondarySystemBackground)
               )
               .clipShape(
                   RoundedRectangle(cornerRadius: 12)
               )

               usernameStatus

           }
           .disabled(viewModel.isSaving)

       }
        //Username Status
       @ViewBuilder
       private var usernameStatus: some View {

           if viewModel.username.isEmpty {

               Text("3–20 letters, numbers or underscores.")
                   .font(.caption)
                   .foregroundStyle(.secondary)

           } else if let error =
                       viewModel.usernameValidationError {

               Text(error)
                   .font(.caption)
                   .foregroundStyle(.red)

           } else if viewModel.isCheckingUsername {

               Text("Checking availability...")
                   .font(.caption)
                   .foregroundStyle(.secondary)

           } else if viewModel.usernameAvailable == true {

               Text("Username is available.")
                   .font(.caption)
                   .foregroundStyle(.green)

           } else if viewModel.usernameAvailable == false {

               Text("This username is already taken.")
                   .font(.caption)
                   .foregroundStyle(.red)

           } else {

               Button("Check availability") {

                   Task {
                       await viewModel
                           .checkUsernameAvailability()
                   }

               }
               .font(.caption)

           }

       }
       //Bio
       private var bioSection: some View {

           VStack(alignment: .leading, spacing: 8) {

               Text("Bio (optional)")
                   .font(.headline)

               TextField(
                   "Tell us about yourself...",
                   text: $viewModel.bio,
                   axis: .vertical
               )
               .lineLimit(3...5)
               .padding()
               .background(
                   Color(.secondarySystemBackground)
               )
               .clipShape(
                   RoundedRectangle(cornerRadius: 12)
               )

               HStack {

                   Spacer()

                   Text("\(viewModel.bio.count)/150")
                       .font(.caption)
                       .foregroundStyle(
                           viewModel.bio.count > 150
                           ? Color.red
                           : Color.secondary
                       )

               }

           }
           .disabled(viewModel.isSaving)

       }
       //Error Message
       @ViewBuilder
       private var errorSection: some View {

           if !viewModel.errorMessage.isEmpty {

               Text(viewModel.errorMessage)
                   .font(.footnote)
                   .foregroundStyle(.red)
                   .multilineTextAlignment(.center)

           }

       }
       //Continue Button
       private var continueButton: some View {

           Button {

               Task {

                   let success = await viewModel.createProfile()

                   if success {
                       await auth.retryProfile()
                   }

               }

           } label: {

               HStack {

                   if viewModel.isSaving {

                       ProgressView()
                           .tint(.white)

                       Text(
                           viewModel.isUploadingImage
                           ? "Uploading photo..."
                           : "Creating profile..."
                       )
                       .fontWeight(.medium)

                   } else {

                       Text("Continue")
                           .fontWeight(.semibold)

                   }

               }
               .frame(maxWidth: .infinity)
               .padding()
               .foregroundStyle(.white)
               .background(
                   viewModel.canSave
                   ? Color.green
                   : Color.gray
               )
               .clipShape(
                   RoundedRectangle(cornerRadius: 12)
               )

           }
           .disabled(!viewModel.canSave)

       }
       //Sign Out
   private var signOutButton: some View {

        Button("Sign out", role: .destructive) {

            auth.logout()

        }
        .font(.subheadline)
        .disabled(
            viewModel.isSaving
            || viewModel.isProcessingImage
            || auth.isDeletingAccount
        )

    }

    
    // Account Deletion

    private var deleteAccountButton: some View {

        Button(role: .destructive) {

            showDeleteAccount = true

        } label: {

            Text("Delete Account")
                .font(.footnote)
                .fontWeight(.medium)
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)

        }
        .disabled(
            viewModel.isSaving
            || viewModel.isProcessingImage
            || auth.isDeletingAccount
        )

    }

}
