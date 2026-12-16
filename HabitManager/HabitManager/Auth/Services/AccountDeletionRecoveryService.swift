//
//  AccountDeletionRecoveryService.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 16/12/2026.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

@MainActor
final class AccountDeletionRecoveryService {

    private let db = Firestore.firestore()

    // Record an account deletion request before
    // performing destructive operations.

    func markDeletionPending(
        uid: String
    ) async throws {

        try verifyCurrentUser(uid)

        let reference = db
            .collection("accountDeletions")
            .document(uid)

        // Use a transaction so repeated deletion requests
        // do not overwrite an existing deletion record.

        _ = try await db.runTransaction {

            transaction, errorPointer in

            do {

                let snapshot = try transaction
                    .getDocument(reference)

                if !snapshot.exists {

                    transaction.setData(
                        [
                            "uid": uid,
                            "status": "pending",
                            "requestedAt": FieldValue.serverTimestamp()
                        ],
                        forDocument: reference
                    )

                }

                return nil

            } catch {

                errorPointer?.pointee = error as NSError

                return nil

            }

        }

        try verifyCurrentUser(uid)

    }

    // Check whether the account has an unfinished deletion request.

    func hasPendingDeletion(
        uid: String
    ) async throws -> Bool {

        try verifyCurrentUser(uid)

        let snapshot = try await db
            .collection("accountDeletions")
            .document(uid)
            .getDocument(source: .server)

        try verifyCurrentUser(uid)

        guard snapshot.exists else {

            return false

        }

        let record = try snapshot.data(
            as: AccountDeletionRecord.self
        )

        return record.isPending

    }

    // Ensure that recovery operations belong to
    // the currently authenticated account.

    private func verifyCurrentUser(
        _ uid: String
    ) throws {

        guard Auth.auth().currentUser?.uid == uid else {

            throw AccountDeletionError.accountMismatch

        }

    }

}

