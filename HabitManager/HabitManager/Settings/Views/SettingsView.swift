//
//  SettingsView.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//


import SwiftUI

struct SettingsView: View {

    @EnvironmentObject var auth: AuthViewModel

    var body: some View {

        Form {

            //Account Information

            Section("Account") {

                if let user = auth.currentUser {

                    LabeledContent(

                        "Name",

                        value: user.name

                    )

                    if let email = user.email {

                        LabeledContent(

                            "Email",

                            value: email

                        )

                    }

                }

            }

            //Account Management

            Section("Account Management") {

                Button {

                    auth.logout()

                } label: {

                    Label(

                        "Log Out",

                        systemImage: "rectangle.portrait.and.arrow.right"

                    )

                }
                .disabled(auth.isDeletingAccount)

                NavigationLink {

                    DeleteAccountView()

                } label: {

                    Label(

                        "Delete Account",

                        systemImage: "trash"

                    )
                    .foregroundStyle(.red)

                }
                .disabled(auth.isDeletingAccount)

            }

        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)

    }

}

#Preview {
    SettingsView()
}
