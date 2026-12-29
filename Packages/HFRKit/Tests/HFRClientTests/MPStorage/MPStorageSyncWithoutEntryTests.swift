// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import Testing
@testable import HFRClient

/// A storage thread whose document has no `0.1` entry never replaces a device copy that has one (#1219); a device with
/// nothing to lose takes it, and a real emptying still applies. Its base is no longer an ancestor of what comes next: the
/// next readable document is united with the device's.
struct MPStorageSyncWithoutEntryTests {
    typealias Fixture = MPStorageSyncFixture
    static let thread = 7
    static let refused = MPStorageSyncError.transport(.document(.noWritableEntry))
    /// Readable documents without a `0.1` entry. No capture shows a client writing one: shapes the codec accepts.
    static let shapes = [
        #"{"data":[]}"#,
        #"{"data":[{"version":"0.2","blacklist":{"list":[{"username":"user4"}]}}]}"#,
        #"{"data":[{"blacklist":{"list":[{"username":"user4"}]}}]}"#
    ]

    private let forum: MergingMPStorageForum
    private let persistence: InMemoryMPStorageSyncPersistence
    private let sync: MPStorageSync

    init() async throws {
        forum = try MergingMPStorageForum(thread: Self.thread, holding: try Self.document(1, 2))
        persistence = InMemoryMPStorageSyncPersistence()
        sync = MPStorageSync(remote: forum, persistence: persistence)
        // The device holds what the thread holds, and nothing waits to be sent.
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(try await shown() == ["user1", "user2"])
    }

    private static func document(_ numbers: Int...) throws -> MPStorageDocument { try document(numbers) }

    private static func document(_ numbers: [Int]) throws -> MPStorageDocument {
        var document = MPStorageTransport.emptyDocument(stamp: Fixture.stamp)
        for number in numbers { _ = try document.addBlocklistEntry(username: "user\(number)", stamp: Fixture.stamp) }
        return document
    }

    private static func names(_ document: MPStorageDocument?) -> Set<String> {
        guard let document, let index = document.writableEntryIndex else { return [] }
        return Set(document.data[index].blocklist?.list.map(\.username) ?? [])
    }

    private func shown() async throws -> Set<String> { Self.names(try await sync.document()) }
    private func held(by thread: Int) async throws -> Set<String> { Self.names(try await forum.document(of: thread)) }

    private func block(_ number: Int) async throws -> Bool {
        try await sync.edit(now: Fixture.now) { try $0.addBlocklistEntry(username: "user\(number)", stamp: $1) }
    }

    /// The stored copy, its base no longer tied to the thread.
    private func storedWithoutItsThread() async -> MPStorageSyncCopy {
        var copy = await persistence.stored
        copy.basePost = nil
        return copy
    }

    // MARK: A device that holds items

    @Test("The sync fails and the device keeps its copy, however often it runs", arguments: shapes)
    func theCopyStays(text: String) async throws {
        let kept = await storedWithoutItsThread()
        await forum.show(Self.thread, text: text)
        for _ in 0..<2 {
            await #expect(throws: Self.refused) { try await sync.sync(now: Fixture.now.addingTimeInterval(60)) }
        }
        // The last successful sync keeps its date too.
        #expect(await persistence.stored == kept)
        #expect(try await shown() == ["user1", "user2"])
        #expect(await forum.writes == 0)
    }

    @Test("Once the thread is replaced, the new one receives everything", arguments: shapes, [true, false])
    func theNewThreadTakesEverything(text: String, hasEdit: Bool) async throws {
        await forum.show(Self.thread, text: text)
        await #expect(throws: Self.refused) { try await sync.sync(now: Fixture.now) }
        if hasEdit {
            #expect(try await block(3))
            await #expect(throws: Self.refused) { try await sync.sync(now: Fixture.now) }
        }
        try await forum.show(nil)
        #expect(try await sync.sync(now: Fixture.now) == .noThread)
        #expect(try await sync.detect(now: Fixture.now) == .notFound)
        try await sync.create(now: Fixture.now)
        let expected: Set = hasEdit ? ["user1", "user2", "user3"] : ["user1", "user2"]
        #expect(try await shown() == expected)
        #expect(try await held(by: MergingMPStorageForum.created) == expected)
        #expect(await persistence.stored.pending == nil)
    }

    @Test("The search finds the thread and the device keeps its copy: the next sync says it", arguments: shapes)
    func aDetectionKeepsTheCopy(text: String) async throws {
        let kept = await storedWithoutItsThread()
        await forum.show(Self.thread, text: text)
        #expect(try await sync.detect(now: Fixture.now.addingTimeInterval(60)) == .found)
        #expect(await persistence.stored == kept)
        await #expect(throws: Self.refused) { try await sync.sync(now: Fixture.now) }
    }

    @Test("A creation that finds the thread fails, and the device keeps its copy", arguments: shapes)
    func aCreationKeepsTheCopy(text: String) async throws {
        let kept = await storedWithoutItsThread()
        await forum.show(Self.thread, text: text)
        await #expect(throws: Self.refused) { try await sync.create(now: Fixture.now.addingTimeInterval(60)) }
        #expect(await persistence.stored == kept)
    }

    @Test("Another thread without an entry takes nothing from the device either", arguments: shapes)
    func anotherThreadWithoutAnEntry(text: String) async throws {
        await forum.show(9, text: text)
        await #expect(throws: Self.refused) { try await sync.sync(now: Fixture.now) }
        #expect(try await shown() == ["user1", "user2"])
        try await forum.show(9, holding: try Self.document(4))
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: true))
        #expect(try await held(by: 9) == ["user1", "user2", "user4"])
    }

    /// Whoever repaired the thread may never have seen the items: what its document lacks was not removed there. The cost: a
    /// removal really made elsewhere meanwhile (user2 in the second document) comes back.
    @Test(
        "The same thread repaired, from scratch or not, is united with the device, after a relaunch too",
        arguments: shapes, [[], [1, 5]]
    )
    func aRepairedThreadIsUnited(text: String, repaired: [Int]) async throws {
        await forum.show(Self.thread, text: text)
        await #expect(throws: Self.refused) { try await sync.sync(now: Fixture.now) }
        try await forum.show(Self.thread, holding: try Self.document(repaired))
        let relaunched = MPStorageSync(remote: forum, persistence: persistence)
        #expect(try await relaunched.sync(now: Fixture.now) == .synced(wrote: true))
        let expected = Set(["user1", "user2"] + repaired.map { "user\($0)" })
        #expect(try await shown() == expected)
        #expect(try await held(by: Self.thread) == expected)
        // The thread is the base's again: a removal made elsewhere from now on applies.
        #expect(await persistence.stored.basePost == Self.thread)
        try await forum.show(Self.thread, holding: try Self.document(2))
        #expect(try await relaunched.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(try await shown() == ["user2"])
    }

    /// The edit is made before the refusal (waiting when the thread is read) or after it.
    @Test("The edits waiting, a removal included, reach the repaired thread", arguments: shapes, [true, false])
    func theEditsReachTheRepairedThread(text: String, editsFirst: Bool) async throws {
        func edit() async throws {
            #expect(try await block(3))
            #expect(try await sync.edit(now: Fixture.now) { try $0.removeBlocklistEntry(username: "user2", stamp: $1) })
        }
        if editsFirst { try await edit() }
        await forum.show(Self.thread, text: text)
        await #expect(throws: Self.refused) { try await sync.sync(now: Fixture.now) }
        if !editsFirst { try await edit() }
        try await forum.show(Self.thread, holding: try Self.document(2, 5))
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: true))
        #expect(try await shown() == ["user1", "user3", "user5"])
        #expect(try await held(by: Self.thread) == ["user1", "user3", "user5"])
        #expect(await persistence.stored.basePost == Self.thread)
        #expect(await persistence.stored.pending == nil)
    }

    @Test("An entry lost between the read and the write: refused, then united the same way", arguments: shapes)
    func anEntryLostBeforeTheWrite(text: String) async throws {
        #expect(try await block(3))
        await forum.replaceAtNextSave(with: text)
        await #expect(throws: Self.refused) { try await sync.sync(now: Fixture.now) }
        #expect(await persistence.stored.basePost == nil)
        try await forum.show(Self.thread, holding: try Self.document())
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: true))
        #expect(try await held(by: Self.thread) == ["user1", "user2", "user3"])
    }

    /// Nothing was read into the device, so « Dernier accès » does not move, and nothing becomes an edit.
    @Test("A detection that takes nothing is not dated, whatever thread the base is from", arguments: shapes, [7, 8, nil])
    func aDetectionThatTakesNothingIsNotDated(text: String, basePost: Int?) async throws {
        for pending in [nil, try MPStorageCodec.encodeForWriting(try Self.document(1, 2, 3))] {
            let copy = MPStorageSyncCopy(
                post: Self.thread, confirmedPost: nil, base: try MPStorageCodec.encodeForWriting(try Self.document(1, 2)),
                basePost: basePost, pending: pending, lastSync: Fixture.now
            )
            let stored = InMemoryMPStorageSyncPersistence(copy)
            await forum.show(Self.thread, text: text)
            let device = MPStorageSync(remote: forum, persistence: stored)
            #expect(try await device.detect(now: Fixture.now.addingTimeInterval(60)) == .found)
            var kept = copy
            // The detection proves the thread (#1260).
            kept.confirmedPost = Self.thread
            // Another thread's base stays that thread's: it did not lose its entry.
            if basePost == Self.thread { kept.basePost = nil }
            #expect(await stored.stored == kept)
        }
    }

    @Test("A real emptying, a 0.1 entry with empty lists, still empties the device")
    func anEmptiedDocumentApplies() async throws {
        try await forum.show(Self.thread, holding: try Self.document())
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(try await shown().isEmpty)
        #expect(try await block(3))
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: true))
        #expect(try await held(by: Self.thread) == ["user3"])
    }

    // MARK: A device with nothing to lose

    /// No copy, a copy that already lacks a `0.1` entry, a copy that is not a document: none blocks the sync.
    @Test("A copy without a 0.1 entry is replaced, by a broken document then by a good one", arguments: shapes, [nil, shapes[0], "x"])
    func aDeviceWithNothingToLoseIsNotStuck(text: String, base: String?) async throws {
        let copy = MPStorageSyncCopy(
            post: Self.thread, confirmedPost: nil, base: base, basePost: base == nil ? nil : Self.thread
        )
        let device = MPStorageSync(remote: forum, persistence: InMemoryMPStorageSyncPersistence(copy))
        await forum.show(Self.thread, text: text)
        #expect(try await device.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(try await device.copy().base == text)
        try await forum.show(Self.thread, holding: try Self.document(1))
        #expect(try await device.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(Self.names(try await device.document()) == ["user1"])
    }
}
