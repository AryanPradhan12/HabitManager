//
//  AppUser.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//


import Foundation

struct AppUser: Codable, Identifiable {

    let id: String
    let name: String
    let email: String?
    let photoURL: String?
    let createdAt: Date

    //Profile onboarding status
    var isProfileComplete: Bool? = nil

    //Determines whether onboarding is required
    var hasCompletedProfile: Bool {
        isProfileComplete ?? false
    }

}
