//
//  TokenStore.swift
//  CreatorOS
//
//  The Better Auth bearer token for /api/v1, kept in the Keychain and
//  nowhere else (never UserDefaults, never a file). Readable after the
//  first unlock so a Siri or Shortcuts run on a locked phone can still save
//  an idea, and never synced to iCloud or restored to another device.
//

import Foundation
import Security

nonisolated enum TokenStore {

    private static let service = "onl.creatoros.api"
    private static let account = "bearerToken"

    enum Failure: Error {
        case keychain(OSStatus)
    }

    /// The saved token, or nil when signed out.
    static func read() -> String? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let token = String(data: data, encoding: .utf8),
              !token.isEmpty
        else { return nil }
        return token
    }

    /// Saves the token, replacing any earlier one.
    static func save(_ token: String) throws {
        let data = Data(token.utf8)
        let update: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        var status = SecItemUpdate(baseQuery as CFDictionary, update as CFDictionary)
        if status == errSecItemNotFound {
            var add = baseQuery
            add.merge(update) { _, new in new }
            status = SecItemAdd(add as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw Failure.keychain(status) }
    }

    static func delete() {
        SecItemDelete(baseQuery as CFDictionary)
    }

    private static var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }
}
