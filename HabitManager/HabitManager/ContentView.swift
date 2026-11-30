//
//  ContentView.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//


import SwiftUI

struct ContentView: View {

    @StateObject private var auth = AuthViewModel()

    var body: some View {

        Group {

            if auth.isLoading {

                ProgressView("Loading HabitManager...")

            } else if auth.userSession != nil {

                HomeView()

            } else {

                LoginView()

            }

        }
        .environmentObject(auth)

    }

}


#Preview {
    ContentView()
}
