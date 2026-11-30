//
//  UsernameValidator.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//

import Foundation

struct UsernameValidator {

    static let minimumLength = 3
    static let maximumLength = 20

    private static let reservedUsernames: Set<String> = [
        "admin",
        "administrator",
        "support",
        "habitmanager",
        "root",
        "system"
    ]

    //Normalise username
    static func normalise(_ username: String) -> String {

        username
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

    }

    //Validate username
    static func validate(_ username: String) -> String? {

        let username = normalise(username)

        guard username.count >= minimumLength else {
            return "Username must contain at least 3 characters."
        }

        guard username.count <= maximumLength else {
            return "Username cannot exceed 20 characters."
        }

        let pattern = "^[a-z0-9_]+$"

        guard username.range(
            of: pattern,
            options: .regularExpression
        ) != nil else {

            return "Only letters, numbers and underscores are allowed."

        }

        guard !reservedUsernames.contains(username) else {
            return "This username is reserved."
        }

        return nil

    }

    //Check validity
    static func isValid(_ username: String) -> Bool {

        validate(username) == nil

    }

}
