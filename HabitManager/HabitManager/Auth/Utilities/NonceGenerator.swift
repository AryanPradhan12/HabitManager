//
//  NonceGenerator.swift
//  HabitManager
//
//  Created by Aryan Pradhan on 30/11/2026.
//

import Foundation
import CryptoKit
import Security

enum NonceGenerator {

    static func randomNonceString() -> String {

        var randomBytes = [UInt8](
            repeating: 0,
            count: 32
        )

        let status = randomBytes.withUnsafeMutableBytes {
            buffer in

            SecRandomCopyBytes(
                kSecRandomDefault,
                buffer.count,
                buffer.baseAddress!
            )
        }

        guard status == errSecSuccess else {
            fatalError("Unable to generate secure nonce.")
        }

        return randomBytes.map {
            String(format: "%02x", $0)
        }.joined()

    }

    static func sha256(_ input: String) -> String {

        let inputData = Data(input.utf8)
        let hashedData = SHA256.hash(data: inputData)

        return hashedData.map {
            String(format: "%02x", $0)
        }.joined()

    }

}
