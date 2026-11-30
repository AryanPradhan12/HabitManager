//
//  LoginView.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//

import SwiftUI
import GoogleSignInSwift
import AuthenticationServices

struct LoginView: View {

    @EnvironmentObject var auth: AuthViewModel

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {

        VStack(spacing: 20) {

            Spacer()

            //Application Logo

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 85))
                .foregroundStyle(.blue)

            //Application Title

            Text("HabitManager")
                .font(.largeTitle)
                .fontWeight(.bold)

            Text("Build better habits together.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Spacer()
                .frame(height: 30)

            //Google Authentication

            GoogleSignInButton {

                Task {

                    await auth.signInWithGoogle()

                }

            }
            .frame(height: 50)
            .disabled(auth.isSigningIn)

            //Apple Authentication

            SignInWithAppleButton(

                .continue,

                onRequest: { request in

                    auth.configureAppleRequest(request)

                },

                onCompletion: { result in

                    Task {

                        await auth.handleAppleSignIn(result)

                    }

                }

            )
            .signInWithAppleButtonStyle(
                colorScheme == .dark ? .white : .black
            )
            .frame(height: 50)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .disabled(auth.isSigningIn)

            // MARK: - Loading Indicator

            if auth.isSigningIn {

                ProgressView()
                    .padding()

            }

            //Error Message

            if !auth.errorMessage.isEmpty {

                Text(auth.errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)

            }

            Spacer()

            //Footer

            Text("Track your progress. Grow together.")
                .font(.footnote)
                .foregroundStyle(.secondary)

        }
        .padding(30)

    }

}

#Preview {
    LoginView()
}
