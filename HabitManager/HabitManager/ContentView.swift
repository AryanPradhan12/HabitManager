//
//  ContentView.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//


import SwiftUI
import FirebaseAuth

struct ContentView: View {

    @StateObject private var auth = AuthViewModel()

    var body: some View {

        Group {

            if auth.isLoading {

                ProgressView()

            } else if auth.userSession == nil {

                LoginView()

            } else if auth.hasPendingDeletion {

                AccountDeletionRecoveryView()
                    .id(auth.userSession?.uid)

            } else if let user = auth.currentUser {

                if user.hasCompletedProfile {

                    HomeView()

                } else {

                    ProfileSetupView(user: user)
                        .id(user.id)

                }

            } else {

                profileLoadingError

            }

        }

        .environmentObject(auth)

    }


    //Profile Loading Error

    private var profileLoadingError: some View {

        VStack(spacing: 20) {

            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 50))
                .foregroundStyle(.orange)

            Text("Unable to load your account")
                .font(.title2)
                .fontWeight(.semibold)

            Text(
                auth.errorMessage.isEmpty
                ? "Please try again."
                : auth.errorMessage
            )
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)

            Button("Try Again") {

                Task {
                    await auth.retryProfile()
                }

            }
            .buttonStyle(.borderedProminent)

            Button("Sign Out", role: .destructive) {

                auth.logout()

            }

        }
        .padding(24)

    }

}

#Preview {

    ContentView()

}
