// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRStorage
@testable import SwiftHFR
import Testing

/// LOT-145: whose reading a window keeps follows the accounts, as `RootView` asks at each session generation.
@MainActor
struct ReadingResumeOwnerTests {
    private let settings = InMemorySettingsStore()

    private func owner(_ accounts: AccountsModel) -> String? { RootView.readingOwner(of: accounts, settings: settings) }

    @Test func theSameAccountIsTheSameOwnerAtTheNextLaunch() async throws {
        let store = try InMemoryCredentialStore(accounts: [Fake.account("user1", main: true)])
        let first = makeModel(store: store)
        await first.restore()
        let second = makeModel(store: store)
        await second.restore()
        let before = try #require(owner(first))
        #expect(owner(second) == before)
    }

    @Test func signingOutAndSwitchingChangeTheOwner() async throws {
        let store = try InMemoryCredentialStore(accounts: [Fake.account("user1", main: true), Fake.account("user2")])
        let accounts = makeModel(store: store)
        await accounts.restore()
        let user1 = try #require(owner(accounts))
        try accounts.select("user2")
        let user2 = try #require(owner(accounts))
        try accounts.select("user1")
        let again = try #require(owner(accounts))
        try accounts.remove("user1")
        try accounts.remove("user2")
        let visitor = try #require(owner(accounts))
        #expect(Set([user1, user2, again, visitor]).count == 4)
    }

    /// Another device removed the account while the app was closed: the next launch finds none, and what was kept is void.
    @Test func anAccountGoneWhileTheAppWasClosedChangesTheOwner() async throws {
        let store = try InMemoryCredentialStore(accounts: [Fake.account("user1", main: true)])
        let first = makeModel(store: store)
        await first.restore()
        let before = try #require(owner(first))
        try store.removeAll()
        let second = makeModel(store: store)
        await second.restore()
        #expect(owner(second) != before)
    }

    /// The Keychain cannot be read (the device is locked): nobody signed out, so nothing is kept, brought back nor voided.
    @Test func anUnreadableAccountStoreVoidsNothing() async throws {
        let readable = makeModel(store: try InMemoryCredentialStore(accounts: [Fake.account("user1", main: true)]))
        await readable.restore()
        let before = try #require(owner(readable))
        let unreadable = makeModel(store: UnreadableCredentialStore())
        await unreadable.restore()
        #expect(unreadable.storeProblem != nil)
        #expect(owner(unreadable) == nil)
        #expect(owner(readable) == before)
    }
}

/// A credential store the Keychain refuses to read.
private struct UnreadableCredentialStore: CredentialStore {
    func load() throws -> AccountBook { throw CredentialStoreError.keychain(status: -25_308) }
    func update<Value>(_ body: (inout AccountBook) throws -> Value) throws -> Value {
        throw CredentialStoreError.keychain(status: -25_308)
    }
    func removeAll() throws { throw CredentialStoreError.keychain(status: -25_308) }
}
