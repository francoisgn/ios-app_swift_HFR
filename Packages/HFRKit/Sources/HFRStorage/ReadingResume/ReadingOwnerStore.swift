// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation

/// Whose reading a window may bring back (LOT-145): one opaque token for the current account, or for a visitor, replaced each time
/// the current account becomes another one.
///
/// A window's saved reading (`ReadingResumePoint`) carries the token of its time and is brought back only under the same one. So a
/// sign-out, an account change or an erase of the account's data voids what every window saved, the closed ones included, whose
/// storage the app cannot reach; signing in again to the same account does not bring it back. The change is also seen at the next
/// launch when it happened while the app was closed (an account another device removed).
///
/// One key, `reading_resume_owner` = `<token> <account key>` (`AccountKey`; nothing after the space for a visitor): device-only,
/// never registered with `syncKeys(_:)`, and overwritten by the change of account, so an erased account's key does not stay.
public struct ReadingOwnerStore: Sendable {
    /// The settings key.
    public static let key = "reading_resume_owner"

    private let settings: any SettingsStore

    /// Creates the store over `settings`.
    public init(settings: any SettingsStore) {
        self.settings = settings
    }

    /// The token of `account` (nil: a visitor), a new one when the stored one is another account's, missing or unreadable.
    public func token(for account: String?) -> String {
        let key = account.map(AccountKey.make) ?? ""
        let stored = settings.rawValue(forKey: Self.key).flatMap(SettingCoercion.string)
        if let parts = stored?.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: false),
           parts.count == 2, !parts[0].isEmpty, parts[1] == key {
            return String(parts[0])
        }
        let token = UUID().uuidString
        settings.setRawValue(.string("\(token) \(key)"), forKey: Self.key)
        return token
    }
}
