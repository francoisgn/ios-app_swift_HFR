// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRNetwork
import Testing
@testable import HFRClient

/// What happens while nothing tells whether a thread is the storage (#1260): a known thread is kept and read, never written to;
/// the MP list is not walked at each call; and no thread is created again and again.
struct MPStorageProofTests {
    typealias Fixture = MPStorageSyncFixture
    typealias Own = MPStorageOwnMessageTests
    typealias Thread = PagedMPStorageForum.Thread
    static let storage = MPStorageCapture.post
    static let limit = MPStorageSyncError.transport(.searchLimitReached(pages: 50))
    static let nextDay = Fixture.now.addingTimeInterval(MPStorageSync.searchInterval)

    /// The copy a version before #1260 left: the thread, and what was read from it.
    static func earlierCopy(_ post: Int = storage) throws -> MPStorageSyncCopy {
        MPStorageSyncCopy(post: post, confirmedPost: nil, base: try Fixture.text(), basePost: post)
    }

    /// The document of the known thread, whose form names nobody.
    static func silentSnapshot(blocking names: [String] = []) throws -> MPStorageSnapshot {
        var snapshot = try Fixture.snapshot(blocking: names)
        snapshot.namesRecipient = false
        return snapshot
    }

    // MARK: A known thread the search cannot settle

    @Test("Past the 50th page: kept and read, an edit waits with its reason, one walk a day, and a reply that lifts it settles it")
    func aThreadPastTheLimitIsKept() async throws {
        let thread = try Own.storageThread(named: false, blocking: ["user5"])
        let forum = PagedMPStorageForum(pages: Array(repeating: [], count: 50) + [[thread]])
        let (sync, persistence) = Own.device(forum, copy: try Self.earlierCopy())
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(await forum.requests.count == 52)
        #expect(try Own.blocked(await persistence.stored.base) == ["user5"])
        #expect(await persistence.stored.post == Self.storage)
        // The edits and launches of the day read the thread, not the list.
        await forum.forget()
        try await Own.block("user9", with: sync)
        for _ in 0..<2 {
            await #expect(throws: Self.limit) { try await sync.sync(now: Fixture.now.addingTimeInterval(3_600)) }
        }
        #expect(await forum.requests.count == 4)
        #expect(await forum.writes.isEmpty)
        #expect(try Own.blocked(await persistence.stored.currentText) == ["user5", "user9"])
        // Rows are sorted by last post (#610): a message in the thread brings it to page 1.
        await forum.show([thread])
        #expect(try await sync.sync(now: Self.nextDay) == .synced(wrote: true))
        #expect(try Own.blocked(await forum.text(of: Self.storage)) == ["user5", "user9"])
        #expect(await persistence.stored.lastMiss == nil)
    }

    @Test("A search that fails after the thread was read: kept, read, undated, and settled by the next one", arguments: [
        MPStorageTransportError.network(.offline), .network(.cancelled), .list(.notAuthenticated("")), .unexpectedPage
    ])
    func aFailedSearchKeepsTheThread(failure: MPStorageTransportError) async throws {
        let read = try Self.silentSnapshot(blocking: ["user5"])
        let remote = ScriptedMPStorageRemote(
            finds: [.failure(failure), .failure(failure), .success(Self.storage)], reads: Array(repeating: .success(read), count: 3),
            saves: [.success(try Fixture.saved(blocking: ["user5", "user9"]))]
        )
        let (sync, persistence) = MPStorageSyncTests.make(try Self.earlierCopy(), remote: remote)
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(await persistence.stored.base == read.text)
        try await Own.block("user9", with: sync)
        await #expect(throws: MPStorageSyncError.transport(failure)) { try await sync.sync(now: Fixture.now) }
        let stored = await persistence.stored
        #expect(stored.post == Self.storage)
        #expect(stored.confirmedPost == nil)
        #expect(stored.lastSearch == nil)
        #expect(try Own.blocked(stored.pending) == ["user5", "user9"])
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: true))
        #expect(await persistence.stored.confirmedPost == Self.storage)
    }

    @Test("The whole list without the thread proves nothing: kept, an edit is refused, and nothing is created beside it")
    func aThreadTheListDoesNotShowIsKept() async throws {
        var thread = try Own.storageThread(named: false)
        thread.isListed = false
        let forum = PagedMPStorageForum([thread])
        let (sync, persistence) = Own.device(forum, copy: try Self.earlierCopy())
        #expect(try await sync.detect(now: Fixture.now) == .found)
        try await Own.block("user9", with: sync)
        await #expect(throws: Own.notProven) { try await sync.sync(now: Fixture.now) }
        await #expect(throws: Own.notProven) { try await sync.create(now: Fixture.now) }
        #expect(await persistence.stored.post == Self.storage)
        #expect(await forum.writes.isEmpty)
    }

    @Test("A document of an earlier version, read from no recorded thread, is not moved to a thread in doubt")
    func aBaseOfUnknownThreadIsNotWrittenInDoubt() async throws {
        let read = try Self.silentSnapshot(blocking: ["user5"])
        let limit = MPStorageTransportError.searchLimitReached(pages: 50)
        for names in [["user5"], ["user8"]] {
            var copy = try Self.earlierCopy()
            copy.base = try Fixture.text(blocking: names)
            copy.basePost = nil
            let remote = ScriptedMPStorageRemote(finds: [.failure(limit)], reads: [.success(read)])
            let (sync, persistence) = MPStorageSyncTests.make(copy, remote: remote)
            if names == ["user5"] {
                // The very document the thread holds: nothing to move.
                #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: false))
                #expect(await persistence.stored.basePost == Self.storage)
            } else {
                await #expect(throws: Self.limit) { try await sync.sync(now: Fixture.now) }
                #expect(await persistence.stored.base == copy.base)
            }
            #expect(await persistence.stored.pending == nil)
            #expect(await remote.calls == [.read(Self.storage), .find])
        }
    }

    @Test("A row that names someone else proves the thread wrong, even when the walk then fails", arguments: [0, 1])
    func aRowNamingSomeoneElseIsAProof(replies: Int) async throws {
        var own = Own.ownMessage(try Fixture.text(), named: false)
        own.replies = replies
        let forum = PagedMPStorageForum([own], [try Own.storageThread(named: false)])
        await forum.cutOff(page: 2)
        let (sync, persistence) = Own.device(forum, copy: try Self.earlierCopy(Own.own))
        await #expect(throws: MPStorageSyncError.transport(.network(.offline))) { try await sync.sync(now: Fixture.now) }
        #expect(await persistence.stored.post == nil)
        await forum.cutOff(page: nil)
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(await persistence.stored.post == Self.storage)
        #expect(await forum.opened(Own.own) > 0)
        #expect(await forum.text(of: Own.own) == own.text)
    }

    @Test("A thread in doubt that lost its 0.1 entry (#1219): the device keeps its items and trusts its base no more")
    func aThreadInDoubtWithoutAnEntryIsRefused() async throws {
        var thread = try Own.storageThread(named: false)
        (thread.isListed, thread.text) = (false, #"{"data":[]}"#)
        let forum = PagedMPStorageForum([thread])
        var copy = try Self.earlierCopy()
        copy.base = try Fixture.text(blocking: ["user5"])
        let (sync, persistence) = Own.device(forum, copy: copy)
        #expect(try await sync.detect(now: Fixture.now) == .found)
        #expect(await persistence.stored.basePost == nil)
        await #expect(throws: MPStorageSyncError.transport(.document(.noWritableEntry))) { try await sync.sync(now: Fixture.now) }
        #expect(try Own.blocked(await persistence.stored.currentText) == ["user5"])
        #expect(await persistence.stored.post == Self.storage)
        #expect(await forum.writes.isEmpty)
    }

    // MARK: One walk a day

    @Test("An account without a storage thread: one walk a day whatever the edits, or when the member asks")
    func aFruitlessSearchIsNotRepeated() async throws {
        let forum = PagedMPStorageForum([], [])
        let copy = MPStorageSyncCopy(confirmedPost: nil, base: try Fixture.text(), basePost: Self.storage)
        let (sync, persistence) = Own.device(forum, copy: copy)
        #expect(try await sync.sync(now: Fixture.now) == .noThread)
        #expect(await forum.listReads == 2)
        // A relaunch of the app keeps the date.
        let relaunched = Own.device(forum, copy: await persistence.stored).sync
        try await Own.block("user9", with: relaunched)
        #expect(try await relaunched.sync(now: Self.nextDay.addingTimeInterval(-1)) == .noThread)
        #expect(await forum.listReads == 2)
        #expect(try await relaunched.sync(now: Self.nextDay) == .noThread)
        #expect(await forum.listReads == 4)
        await forum.show([try Own.storageThread(named: false)])
        #expect(try await relaunched.sync(now: Self.nextDay, searchesAgain: true) == .synced(wrote: true))
    }

    @Test("A cached thread deleted since is looked for at once, whatever the last search said")
    func aThreadProvenWrongIsSearchedAtOnce() async throws {
        var copy = try Self.earlierCopy()
        (copy.lastSearch, copy.lastMiss) = (Fixture.now, .limitReached)
        let remote = ScriptedMPStorageRemote(
            finds: [.success(42)], reads: [.failure(.notAddressed), .success(try Fixture.snapshot(post: 42))]
        )
        let (sync, _) = MPStorageSyncTests.make(copy, remote: remote)
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: false))
    }

    // MARK: Forms

    @Test("An unreadable document in a thread whose form names the recipient costs no search")
    func anUnreadableDocumentKeepsTheFormsProof() async throws {
        let forum = PagedMPStorageForum([Thread(post: Self.storage, row: "MultiMP", form: "multimp", text: "{")])
        let (sync, persistence) = Own.device(forum, copy: try Self.earlierCopy())
        await #expect(throws: MPStorageSyncError.transport(.invalidDocument)) { try await sync.sync(now: Fixture.now) }
        #expect(await forum.requests.count == 2)
        #expect(await persistence.stored.confirmedPost == Self.storage)
    }

    @Test("A form HFR refuses, of a message to another member, does not hide the storage thread further down")
    func aRefusedFormDoesNotEndTheSearch() async throws {
        var own = Own.ownMessage("Bonjour", named: false)
        own.refusesForm = true
        let forum = PagedMPStorageForum([own], [try Own.storageThread(named: false)])
        #expect(try await Own.device(forum).sync.detect(now: Fixture.now) == .found)
        await forum.show([own])
        await #expect(throws: Own.notProven) { try await Own.device(forum).sync.detect(now: Fixture.now) }
    }

    @Test("A message that could not be read does not hide the thread further down; without one, the search did not end")
    func anUnreadCandidateLeavesTheSearchOpen() async throws {
        let first = try #require(URL(string: "https://forum.hardware.fr/forum1.php?config=hfr.inc&cat=prive&page=1"))
        for thread in [42, nil] {
            let result = await MPStorageTransport.walk(
                from: first, maximumPages: 1,
                fetch: { _ in MPStorageListWalkTests.page(1, next: nil, candidates: [7, 42]) },
                verdict: { post, _ in post == thread ? .storage : post == 7 ? .unknown(.network(.timedOut)) : .foreign }
            )
            #expect(result == MPStorageSearchResult(thread: thread, failure: thread == nil ? .network(.timedOut) : nil))
        }
    }

    // MARK: Creation

    @Test("A creation whose row does not name the recipient is made once, relaunch or not")
    func anUnprovenCreationIsNotRepeated() async throws {
        let forum = PagedMPStorageForum([])
        await forum.willCreate(Thread(post: Self.storage, row: "Profil supprimé", form: nil, text: ""))
        let (sync, persistence) = Own.device(forum)
        #expect(try await sync.detect(now: Fixture.now) == .notFound)
        await #expect(throws: MPStorageSyncError.transport(.notFoundAfterCreation)) { try await sync.create(now: Fixture.now) }
        for loop in [sync, Own.device(forum, copy: await persistence.stored).sync] {
            await #expect(throws: Own.notProven) { try await loop.create(now: Fixture.now) }
            await #expect(throws: Own.notProven) { try await loop.detect(now: Fixture.now) }
        }
        #expect(await forum.writes.count == 1)
        // HFR names the recipient at last.
        await forum.show([try Own.storageThread(named: false)])
        #expect(try await sync.detect(now: Fixture.now) == .found)
        #expect(await forum.writes.count == 1)
    }

    @Test("A creation is stopped by a message left out, before the POST, even without a detection first")
    func aCreationBesideAMessageLeftOutIsRefused() async throws {
        let forum = PagedMPStorageForum([Own.ownMessage("Bonjour", named: false)])
        let (sync, persistence) = Own.device(forum)
        await #expect(throws: Own.notProven) { try await sync.create(now: Fixture.now) }
        #expect(await forum.writes.isEmpty)
        #expect(await persistence.stored.lastMiss == .recipientNotProven)
    }
}
