
//
//  HomeView.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//

import SwiftUI

struct HomeView: View {

    @EnvironmentObject var auth: AuthViewModel

    // Retrieve the user's HabitManager profile.

    @StateObject private var profileViewModel = ProfileViewModel()

    var body: some View {

        NavigationStack {

            VStack(spacing: 20) {

                Spacer()

                if let user = auth.currentUser {

                    if profileViewModel.isLoading {

                        ProgressView("Loading profile...")

                    } else if let profile = profileViewModel.profile {

                        // Profile Picture

                        profileImage(profile)

                        // User Information

                        Text("Welcome, \(profile.name)!")
                            .font(.title)
                            .fontWeight(.bold)
                            .multilineTextAlignment(.center)

                        Text("@\(profile.username)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        if let email = user.email {

                            Text(email)
                                .foregroundStyle(.secondary)

                        }

                        Text("Your habits will appear here.")
                            .foregroundStyle(.secondary)

                    } else {

                        Text("Unable to load your profile.")

                        if !profileViewModel.errorMessage.isEmpty {

                            Text(profileViewModel.errorMessage)
                                .font(.footnote)
                                .foregroundStyle(.red)
                                .multilineTextAlignment(.center)

                        }

                        Button("Retry") {

                            Task {

                                await profileViewModel.loadProfile(
                                    uid: user.id
                                )

                            }

                        }

                    }

                } else {

                    Text("Unable to load your account.")

                    Button("Retry") {

                        Task {

                            await auth.retryProfile()

                        }

                    }

                }

                Spacer()

                // Error Message

                if !auth.errorMessage.isEmpty {

                    Text(auth.errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)

                }

                // Logout

                Button(role: .destructive) {

                    auth.logout()

                } label: {

                    Text("Log Out")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.red.opacity(0.1))
                        .clipShape(
                            RoundedRectangle(cornerRadius: 12)
                        )

                }

            }
            .padding(30)
            .navigationTitle("HabitManager")
            .toolbar {

                ToolbarItemGroup(placement: .topBarTrailing) {

                    // Navigate to the user's profile.

                    if let user = auth.currentUser {

                        NavigationLink {

                            ProfileView(uid: user.id)

                        } label: {

                            Image(systemName: "person.crop.circle")

                        }

                    }

                    // Navigate to settings.

                    NavigationLink {

                        SettingsView()

                    } label: {

                        Image(systemName: "gearshape")

                    }

                }

            }
            .task(id: auth.currentUser?.id) {

                // Load the latest profile whenever the
                // homepage appears or the account changes.

                if let user = auth.currentUser {

                    await profileViewModel.loadProfile(
                        uid: user.id
                    )

                }

            }

        }

    }

    // Profile Picture

    private func profileImage(
        _ profile: UserProfile
    ) -> some View {

        Group {

            if let url = versionedImageURL(profile) {

                AsyncImage(url: url) { phase in

                    if let image = phase.image {

                        image
                            .resizable()
                            .scaledToFill()

                    } else {

                        placeholderImage

                    }

                }

            } else {

                placeholderImage

            }

        }
        .frame(width: 100, height: 100)
        .clipShape(Circle())

    }

    // Default Profile Picture

    private var placeholderImage: some View {

        Image(systemName: "person.crop.circle.fill")
            .resizable()
            .scaledToFit()
            .foregroundStyle(.green)

    }

    // Prevent outdated profile pictures from being cached.

    private func versionedImageURL(
        _ profile: UserProfile
    ) -> URL? {

        guard let imageURL = profile.profileImageURL,
              var components = URLComponents(
                  string: imageURL
              ) else {

            return nil

        }

        var queryItems = components.queryItems ?? []

        queryItems.removeAll {

            $0.name == "v"

        }

        queryItems.append(

            URLQueryItem(
                name: "v",
                value: String(
                    profile.updatedAt.timeIntervalSince1970
                )
            )

        )

        components.queryItems = queryItems

        return components.url

    }

}
