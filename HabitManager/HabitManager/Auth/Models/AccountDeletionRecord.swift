//
//  AccountDeletionRecord.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 16/12/2026.
//

import Foundation

// Represents a persistent account deletion request.

struct AccountDeletionRecord: Codable, Identifiable {

    let uid: String

    let status: String

    let requestedAt: Date

    var id: String {

        uid

    }

    var isPending: Bool {

        status == "pending"

    }

}

