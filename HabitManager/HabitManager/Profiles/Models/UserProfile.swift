//
//  UserProfile.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//


import Foundation

struct UserProfile: Codable, Identifiable {

    let id: String

    var name: String
    var username: String
    var bio: String
    var profileImageURL: String?

    let createdAt: Date
    var updatedAt: Date

}

