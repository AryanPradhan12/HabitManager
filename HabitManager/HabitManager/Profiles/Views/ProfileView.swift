//
//  ProfileView.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//

import SwiftUI

struct ProfileView: View {

    @EnvironmentObject private var auth: AuthViewModel

    @StateObject private var viewModel = ProfileViewModel()

    @State private var showEditProfile = false

    let uid: String

    // Check whether the profile belongs to the current user.

    private var isOwnProfile: Bool {

        auth.currentUser?.id == uid

    }

    var body: some View {

        Group {

            if viewModel.isLoading {

                ProgressView("Loading profile...")

            } else if let profile = viewModel.profile {

                profileContent(profile)

            } else {

                errorContent

            }

        }
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: uid) {

            await viewModel.loadProfile(uid: uid)

        }
        .sheet(isPresented: $showEditProfile) {

            if let profile = viewModel.profile,
               isOwnProfile {

                EditProfileView(profile: profile) {

                    await viewModel.loadProfile(uid: uid)

                }

            }

        }

    }

    //Profile Content

    private func profileContent(
        _ profile: UserProfile
    ) -> some View {

        ScrollView {

            VStack(spacing: 24) {

                profileHeader(profile)

                if isOwnProfile {

                    editProfileButton

                }

                Divider()

                membershipSection(profile)

            }
            .padding(24)

        }
        .refreshable {

            await viewModel.loadProfile(uid: uid)

        }

    }

    //Profile Header

    private func profileHeader(
        _ profile: UserProfile
    ) -> some View {

        VStack(spacing: 12) {

            profileImage(profile)

            Text(profile.name)
                .font(.title)
                .fontWeight(.bold)

            Text("@\(profile.username)")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if !profile.bio.isEmpty {

                Text(profile.bio)
                    .font(.body)
                    .multilineTextAlignment(.center)

            }

        }
        .frame(maxWidth: .infinity)

    }

    //Profile Image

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
        .frame(width: 110, height: 110)
        .clipShape(Circle())

    }

    
    // Generate a versioned image URL to refresh cached images.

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

    //Placeholder Image

    private var placeholderImage: some View {

        Image(systemName: "person.crop.circle.fill")
            .resizable()
            .scaledToFit()
            .foregroundStyle(.green)

    }

    // Edit Profile Button

    private var editProfileButton: some View {

        Button {

            showEditProfile = true

        } label: {

            Text("Edit Profile")
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity)
                .padding()
                .foregroundStyle(.white)
                .background(Color.green)
                .clipShape(
                    RoundedRectangle(cornerRadius: 12)
                )

        }

    }

    //Membership Information

    private func membershipSection(
        _ profile: UserProfile
    ) -> some View {

        HStack(spacing: 10) {

            Image(systemName: "calendar")

            Text(
                "Member since \(profile.createdAt.formatted(.dateTime.month(.wide).year()))"
            )

            Spacer()

        }
        .font(.subheadline)
        .foregroundStyle(.secondary)

    }

    //Error Content

    private var errorContent: some View {

        VStack(spacing: 16) {

            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 45))
                .foregroundStyle(.orange)

            Text("Unable to load profile")
                .font(.headline)

            Text(
                viewModel.errorMessage.isEmpty
                ? "Please try again."
                : viewModel.errorMessage
            )
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)

            Button("Try Again") {

                Task {

                    await viewModel.loadProfile(uid: uid)

                }

            }
            .buttonStyle(.borderedProminent)

        }
        .padding(24)

    }

}
