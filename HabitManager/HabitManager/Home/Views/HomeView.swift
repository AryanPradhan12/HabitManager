//
//  HomeView.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//


import SwiftUI

struct HomeView: View {
    @EnvironmentObject var auth: AuthViewModel
    var body: some View {

        NavigationStack {

            VStack(spacing: 20) {

                Spacer()

                if let user = auth.currentUser {

                    //Profile Picture

                    if let photoURL = user.photoURL,
                       let url = URL(string: photoURL) {

                        AsyncImage(url: url) { image in

                            image
                                .resizable()
                                .scaledToFill()

                        } placeholder: {

                            Image(
                                systemName: "person.crop.circle.fill"
                            )
                            .resizable()
                            .foregroundStyle(.blue)

                        }
                        .frame(width: 100, height: 100)
                        .clipShape(Circle())

                    } else {

                        Image(
                            systemName: "person.crop.circle.fill"
                        )
                        .font(.system(size: 100))
                        .foregroundStyle(.blue)

                    }

                    //User Information

                    Text("Welcome, \(user.name)!")
                        .font(.title)
                        .fontWeight(.bold)
                        .multilineTextAlignment(.center)

                    if let email = user.email {

                        Text(email)
                            .foregroundStyle(.secondary)

                    }

                    Text("Your habits will appear here.")
                        .foregroundStyle(.secondary)

                } else {

                    Text("Unable to load your profile.")

                    Button("Retry") {
                        Task {
                            await auth.retryProfile()
                        }
                    }
                }

                Spacer()

                //Error Message

                if !auth.errorMessage.isEmpty {

                    Text(auth.errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                //Logout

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

                ToolbarItem(placement: .topBarTrailing) {

                    NavigationLink {

                        SettingsView()

                    } label: {

                        Image(systemName: "gearshape")

                    }

                }

            }

        }

    }

}


#Preview {
    HomeView()
}
