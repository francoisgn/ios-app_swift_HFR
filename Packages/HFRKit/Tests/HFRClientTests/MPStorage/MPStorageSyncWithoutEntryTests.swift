// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import Testing
@testable import HFRClient

/// A storage thread whose document has no `0.1` entry never replaces a device copy that has one (#1219); a device with
/// nothing to lose takes it, and a real emptying still applies.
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

    private static func document(_ numbers: Int...) throws -> MPStorageDocument {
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

    // MARK: A device that holds items

    @Test("The sync fails and the device keeps its copy, however often it runs", arguments: shapes)
    func theCopyStays(text: String) async throws {
        let before = await persistence.stored
        await forum.show(Self.thread, text: text)
        for _ in 0..<2 {
            await #expect(throws: Self.refused) { try await sync.sync(now: Fixture.now.addingTimeInterval(60)) }
        }
        // The last successful sync keeps its date too.
        #expect(await persistence.stored == before)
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
        let before = await persistence.stored
        await forum.show(Self.thread, text: text)
        #expect(try await sync.detect(now: Fixture.now.addingTimeInterval(60)) == .found)
        #expect(await persistence.stored == before)
        await #expect(throws: Self.refused) { try await sync.sync(now: Fixture.now) }
    }

    @Test("A creation that finds the thread fails, and the device keeps its copy", arguments: shapes)
    func aCreationKeepsTheCopy(text: String) async throws {
        let before = await persistence.stored
        await forum.show(Self.thread, text: text)
        await #expect(throws: Self.refused) { try await sync.create(now: Fixture.now.addingTimeInterval(60)) }
        #expect(await persistence.stored == before)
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

    @Test("The same thread repaired: its document is taken again, removals included", arguments: shapes)
    func aRepairedThreadSyncs(text: String) async throws {
        await forum.show(Self.thread, text: text)
        await #expect(throws: Self.refused) { try await sync.sync(now: Fixture.now) }
        try await forum.show(Self.thread, holding: try Self.document(1, 5))
        #expect(try await sync.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(try await shown() == ["user1", "user5"])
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
        let copy = MPStorageSyncCopy(post: Self.thread, base: base, basePost: base == nil ? nil : Self.thread)
        let device = MPStorageSync(remote: forum, persistence: InMemoryMPStorageSyncPersistence(copy))
        await forum.show(Self.thread, text: text)
        #expect(try await device.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(try await device.copy().base == text)
        try await forum.show(Self.thread, holding: try Self.document(1))
        #expect(try await device.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(Self.names(try await device.document()) == ["user1"])
    }
}
