// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRStorage
import Testing

/// LOT-145: the token that voids what every window saved once the current account becomes another one.
struct ReadingOwnerStoreTests {
    private let settings = InMemorySettingsStore()
    private var store: ReadingOwnerStore { ReadingOwnerStore(settings: settings) }

    @Test func theSameAccountKeepsItsTokenAcrossLaunchesAndSpellings() {
        let token = store.token(for: "User1")
        #expect(!token.isEmpty)
        #expect(store.token(for: "User1") == token)
        #expect(store.token(for: "user1") == token)
    }

    @Test func signingOutAndInAgainGivesAnotherToken() {
        let before = store.token(for: "user1")
        let visitor = store.token(for: nil)
        let after = store.token(for: "user1")
        #expect(Set([before, visitor, after]).count == 3)
    }

    @Test func aRoundTripThroughAnotherAccountGivesAnotherToken() {
        let before = store.token(for: "user1")
        let other = store.token(for: "user2")
        #expect(other != before)
        #expect(store.token(for: "user1") != before)
    }

    @Test func aVisitorKeepsTheTokenWhileNobodySignsIn() {
        let token = store.token(for: nil)
        #expect(store.token(for: nil) == token)
    }

    /// The account's key goes with the account: nothing of an erased account stays under the setting.
    @Test func theKeyOfTheAccountBeforeIsNotKept() {
        _ = store.token(for: "user1")
        _ = store.token(for: nil)
        guard case .string(let raw) = settings.rawValue(forKey: ReadingOwnerStore.key) else {
            Issue.record("nothing stored")
            return
        }
        #expect(!raw.contains("user1"))
    }

    @Test(arguments: [SettingRawValue.string("damaged"), .string(" user1"), .string(""), .int(4)])
    func anUnreadableValueIsReplaced(raw: SettingRawValue) {
        settings.setRawValue(raw, forKey: ReadingOwnerStore.key)
        let token = store.token(for: "user1")
        #expect(!token.isEmpty)
        #expect(store.token(for: "user1") == token)
    }

    /// A pseudo may hold a space: only the first one separates.
    @Test func aPseudoWithASpaceIsOneAccount() {
        let token = store.token(for: "user one")
        #expect(store.token(for: "user one") == token)
        #expect(store.token(for: "user two") != token)
    }
}
