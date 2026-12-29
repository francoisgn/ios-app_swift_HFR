// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import Testing
@testable import HFRClient

/// The merge base belongs to the thread it was read from (#1160): a new or another storage thread never removes what the
/// device holds, and the same thread found again never brings back what was removed.
struct MPStorageSyncThreadChangeTests {
    typealias Fixture = MPStorageSyncFixture
    static let old = 7

    /// The three synced sections of a document, by item: `n` stands for pseudo `user<n>`, a bookmark and a flag.
    struct Items: Equatable {
        var pseudos: Set<String>
        var bookmarks: Set<Int>
        var flags: Set<Int>

        init(_ document: MPStorageDocument?) {
            let entry = document.flatMap { document in document.writableEntryIndex.map { document.data[$0] } }
            pseudos = Set(entry?.blocklist?.list.map(\.username) ?? [])
            bookmarks = Set(entry?.bookmarks?.list.map(\.numreponse) ?? [])
            flags = Set(entry?.mpFlags?.list.map(\.topic) ?? [])
        }

        init(_ numbers: Int...) {
            pseudos = Set(numbers.map { "user\($0)" })
            bookmarks = Set(numbers)
            flags = Set(numbers)
        }
    }

    private static func bookmark(_ number: Int) -> MPStorageBookmark {
        MPStorageBookmark(topic: 100, category: "13", numreponse: number, author: "user9", label: "label")
    }

    @Sendable private static func add(_ number: Int, to document: inout MPStorageDocument, _ stamp: MPStorageStamp) throws -> Bool {
        _ = try document.addBlocklistEntry(username: "user\(number)", stamp: stamp)
        _ = try document.addBookmark(bookmark(number), stamp: stamp)
        return try document.upsertMPFlag(MPStorageMPFlag(topic: number, page: 2), stamp: stamp)
    }

    @Sendable private static func remove(
        _ number: Int, from document: inout MPStorageDocument, _ stamp: MPStorageStamp
    ) throws -> Bool {
        _ = try document.removeBlocklistEntry(username: "user\(number)", stamp: stamp)
        _ = try document.removeBookmark(id: bookmark(number).id, stamp: stamp)
        return try document.removeMPFlag(topic: number, stamp: stamp)
    }

    private static func document(_ numbers: Int...) throws -> MPStorageDocument {
        var document = MPStorageTransport.emptyDocument(stamp: Fixture.stamp)
        for number in numbers { _ = try add(number, to: &document, Fixture.stamp) }
        return document
    }

    /// One device over one forum; `relaunch` is a new loop over the same stored copy.
    private struct Device {
        let forum: MergingMPStorageForum
        let persistence: InMemoryMPStorageSyncPersistence
        private(set) var sync: MPStorageSync

        init(forum: MergingMPStorageForum, copy: MPStorageSyncCopy = MPStorageSyncCopy()) {
            self.forum = forum
            persistence = InMemoryMPStorageSyncPersistence(copy)
            sync = MPStorageSync(remote: forum, persistence: persistence)
        }

        mutating func relaunch() { sync = MPStorageSync(remote: forum, persistence: persistence) }

        func shown() async throws -> Items { Items(try await sync.document()) }
        func held(by thread: Int) async throws -> Items { Items(try await forum.document(of: thread)) }
    }

    /// A device that synced items 1 and 2 with thread `old`.
    private static func syncedDevice() async throws -> Device {
        let device = Device(forum: try MergingMPStorageForum(thread: old, holding: try document(1, 2)))
        #expect(try await device.sync.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(try await device.shown() == Items(1, 2))
        return device
    }

    // MARK: A new or another thread

    @Test("#1160: the thread is gone, an edit waits, a new thread is created: nothing leaves the device", arguments: [true, false])
    func aCreatedThreadTakesWhatTheDeviceHolds(relaunched: Bool) async throws {
        var device = try await Self.syncedDevice()
        try await device.forum.show(nil)
        #expect(try await device.sync.edit(now: Fixture.now) { try Self.add(3, to: &$0, $1) })
        #expect(try await device.sync.sync(now: Fixture.now) == .noThread)
        if relaunched { device.relaunch() }
        #expect(try await device.sync.detect(now: Fixture.now) == .notFound)
        try await device.sync.create(now: Fixture.now)
        #expect(try await device.shown() == Items(1, 2, 3))
        #expect(try await device.held(by: MergingMPStorageForum.created) == Items(1, 2, 3))
        #expect(await device.persistence.stored.pending == nil)
    }

    @Test func aCreatedThreadTakesWhatTheDeviceHoldsWithoutAnEdit() async throws {
        let device = try await Self.syncedDevice()
        try await device.forum.show(nil)
        #expect(try await device.sync.sync(now: Fixture.now) == .noThread)
        try await device.sync.create(now: Fixture.now)
        #expect(try await device.shown() == Items(1, 2))
        #expect(try await device.held(by: MergingMPStorageForum.created) == Items(1, 2))
    }

    @Test("Another thread is united with the device's document", arguments: [true, false], [true, false])
    func anotherThreadKeepsBothSides(hasEdit: Bool, detected: Bool) async throws {
        let device = try await Self.syncedDevice()
        if hasEdit { _ = try await device.sync.edit(now: Fixture.now) { try Self.add(3, to: &$0, $1) } }
        try await device.forum.show(42, holding: try Self.document(4))
        if detected {
            #expect(try await device.sync.detect(now: Fixture.now) == .found)
            #expect(try await device.shown() == (hasEdit ? Items(1, 2, 3) : Items(1, 2)))
        }
        #expect(try await device.sync.sync(now: Fixture.now) == .synced(wrote: true))
        let expected = hasEdit ? Items(1, 2, 3, 4) : Items(1, 2, 4)
        #expect(try await device.shown() == expected)
        #expect(try await device.held(by: 42) == expected)
        // From then on that thread's own base serves: an item removed there leaves the device.
        try await device.forum.show(42, holding: try Self.document(1, 4))
        #expect(try await device.sync.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(try await device.shown() == Items(1, 4))
    }

    @Test("A read or a write of the new thread that fails loses nothing", arguments: [true, false], [true, false])
    func aFailureOnTheNewThreadLosesNothing(hasEdit: Bool, failsRead: Bool) async throws {
        var device = try await Self.syncedDevice()
        if hasEdit { _ = try await device.sync.edit(now: Fixture.now) { try Self.add(3, to: &$0, $1) } }
        try await device.forum.show(42, holding: try Self.document(4))
        await device.forum.fail(reads: failsRead, saves: !failsRead)
        await #expect(throws: MPStorageSyncError.transport(.network(.offline))) { try await device.sync.sync(now: Fixture.now) }
        #expect(try await device.shown() == (hasEdit ? Items(1, 2, 3) : Items(1, 2)))
        await device.forum.fail()
        device.relaunch()
        #expect(try await device.sync.sync(now: Fixture.now) == .synced(wrote: true))
        #expect(try await device.held(by: 42) == (hasEdit ? Items(1, 2, 3, 4) : Items(1, 2, 4)))
    }

    // MARK: The same thread, missed once

    /// How the thread is found again: by a sync, by the switch-on's search, or by the creation's own search.
    enum Way: CaseIterable { case sync, detect, create }

    private static func findAgain(_ device: Device, way: Way) async throws {
        switch way {
        case .sync: break
        case .detect: #expect(try await device.sync.detect(now: Fixture.now) == .found)
        case .create: try await device.sync.create(now: Fixture.now)
        }
        // The next day's sync searches again, a day after the one that missed the thread (#1260).
        _ = try await device.sync.sync(now: Fixture.now.addingTimeInterval(MPStorageSync.searchInterval))
    }

    @Test("Removed by another device while the thread was missed", arguments: Way.allCases, [true, false])
    func whatAnotherDeviceRemovedStaysRemoved(way: Way, relaunched: Bool) async throws {
        var device = try await Self.syncedDevice()
        try await device.forum.show(nil)
        #expect(try await device.sync.sync(now: Fixture.now) == .noThread)
        if relaunched { device.relaunch() }
        try await device.forum.show(Self.old, holding: try Self.document(1))
        try await Self.findAgain(device, way: way)
        #expect(try await device.shown() == Items(1))
        #expect(try await device.held(by: Self.old) == Items(1))
        #expect(await device.forum.writes == 0)
    }

    @Test("Removed here while the thread was missed", arguments: Way.allCases, [true, false])
    func whatThisDeviceRemovedStaysRemoved(way: Way, relaunched: Bool) async throws {
        var device = try await Self.syncedDevice()
        try await device.forum.show(nil)
        #expect(try await device.sync.sync(now: Fixture.now) == .noThread)
        #expect(try await device.sync.edit(now: Fixture.now) { try Self.remove(2, from: &$0, $1) })
        if relaunched { device.relaunch() }
        // Another device added item 5 meanwhile.
        try await device.forum.show(Self.old, holding: try Self.document(1, 2, 5))
        try await Self.findAgain(device, way: way)
        #expect(try await device.shown() == Items(1, 5))
        #expect(try await device.held(by: Self.old) == Items(1, 5))
    }

    @Test("The old thread comes back after another one was seen but never written")
    func theOldThreadComesBackAfterAFailureOnAnother() async throws {
        let device = try await Self.syncedDevice()
        try await device.forum.show(42, holding: try Self.document(4))
        #expect(try await device.sync.detect(now: Fixture.now) == .found)
        try await device.forum.show(Self.old, holding: try Self.document(1))
        #expect(try await device.sync.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(try await device.shown() == Items(1))
    }

    // MARK: A copy of an earlier version

    /// Earlier versions stored the id of a new thread beside the old thread's base (a pending edit, or a read that failed), so
    /// the id says nothing sure about the base: both sides are kept.
    @Test("A stored base without its thread never removes anything", arguments: [old, nil], [true, false])
    func aBaseOfUnknownThreadKeepsBothSides(post: Int?, hasEdit: Bool) async throws {
        let base = try MPStorageCodec.encodeForWriting(try Self.document(1, 2))
        let pending = hasEdit ? try MPStorageCodec.encodeForWriting(try Self.document(1, 2, 3)) : nil
        let forum = try MergingMPStorageForum(thread: Self.old, holding: try Self.document(4))
        let device = Device(forum: forum, copy: MPStorageSyncCopy(
            post: post, confirmedPost: nil, base: base, basePost: nil, pending: pending
        ))
        #expect(try await device.sync.sync(now: Fixture.now) == .synced(wrote: true))
        let expected = hasEdit ? Items(1, 2, 3, 4) : Items(1, 2, 4)
        #expect(try await device.shown() == expected)
        #expect(try await device.held(by: Self.old) == expected)
    }

    @Test("A stored base without its thread, equal to the forum's document, writes nothing")
    func aBaseOfUnknownThreadUnchangedWritesNothing() async throws {
        let document = try Self.document(1, 2)
        let forum = try MergingMPStorageForum(thread: Self.old, holding: document)
        let copy = MPStorageSyncCopy(
            post: Self.old, confirmedPost: nil, base: try MPStorageCodec.encodeForWriting(document), basePost: nil
        )
        let device = Device(forum: forum, copy: copy)
        #expect(try await device.sync.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(await forum.writes == 0)
        #expect(await device.persistence.stored.pending == nil)
        // Its thread is known from then on.
        try await forum.show(Self.old, holding: try Self.document(1))
        #expect(try await device.sync.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(try await device.shown() == Items(1))
    }
}

// MARK: - What was removed here, and documents without a writable entry

extension MPStorageSyncThreadChangeTests {
    /// The base's thread: another one, or not recorded (an earlier version's copy).
    @Test("A removal not sent yet holds on a thread that is not the base's", arguments: [9, nil], [true, false])
    func aPendingRemovalIsNotUndone(basePost: Int?, failsFirst: Bool) async throws {
        let forum = try MergingMPStorageForum(thread: Self.old, holding: try Self.document(1, 2, 4))
        var device = Device(forum: forum, copy: MPStorageSyncCopy(
            post: Self.old, confirmedPost: nil, base: try MPStorageCodec.encodeForWriting(try Self.document(1, 2, 3)),
            basePost: basePost,
            pending: try MPStorageCodec.encodeForWriting(try Self.document(1, 3))
        ))
        if failsFirst {
            await forum.fail(saves: true)
            await #expect(throws: MPStorageSyncError.transport(.network(.offline))) { try await device.sync.sync(now: Fixture.now) }
            #expect(try await device.shown() == Items(1, 3))
            await forum.fail()
            device.relaunch()
            #expect(try await device.sync.detect(now: Fixture.now) == .found)
        }
        #expect(try await device.sync.sync(now: Fixture.now) == .synced(wrote: true))
        #expect(try await device.shown() == Items(1, 3, 4))
        #expect(try await device.held(by: Self.old) == Items(1, 3, 4))
    }

    @Test("A removal made once the document waits for another thread holds too")
    func aRemovalAfterTheCarryOverIsNotUndone() async throws {
        let device = try await Self.syncedDevice()
        try await device.forum.show(42, holding: try Self.document(1, 2, 4))
        #expect(try await device.sync.detect(now: Fixture.now) == .found)
        #expect(try await device.sync.edit(now: Fixture.now) { try Self.remove(2, from: &$0, $1) })
        #expect(try await device.sync.sync(now: Fixture.now) == .synced(wrote: true))
        #expect(try await device.shown() == Items(1, 4))
        #expect(try await device.held(by: 42) == Items(1, 4))
    }

    @Test("A base without a 0.1 entry is not carried over: the forum's document is adopted", arguments: [9, nil])
    func aBaseWithoutAWritableEntryIsReplaced(basePost: Int?) async throws {
        let forum = try MergingMPStorageForum(thread: Self.old, holding: try Self.document(1))
        let device = Device(forum: forum, copy: MPStorageSyncCopy(
            post: Self.old, confirmedPost: nil, base: #"{"data":[]}"#, basePost: basePost
        ))
        #expect(try await device.sync.sync(now: Fixture.now) == .synced(wrote: false))
        #expect(await device.persistence.stored.pending == nil)
        #expect(try await device.shown() == Items(1))
        #expect(try await device.sync.edit(now: Fixture.now) { try Self.add(3, to: &$0, $1) })
        #expect(try await device.sync.sync(now: Fixture.now) == .synced(wrote: true))
        #expect(try await device.held(by: Self.old) == Items(1, 3))
    }

    @Test("A broken thread deleted, then a new one created: the storage works again")
    func aThreadCreatedAfterABrokenOneWorks() async throws {
        let forum = MergingMPStorageForum(thread: Self.old, text: #"{"data":[]}"#)
        let device = Device(forum: forum)
        #expect(try await device.sync.sync(now: Fixture.now) == .synced(wrote: false))
        try await forum.show(nil)
        #expect(try await device.sync.sync(now: Fixture.now) == .noThread)
        try await device.sync.create(now: Fixture.now)
        #expect(await device.persistence.stored.pending == nil)
        #expect(try await device.sync.edit(now: Fixture.now) { try Self.add(3, to: &$0, $1) })
        #expect(try await device.sync.sync(now: Fixture.now) == .synced(wrote: true))
        #expect(try await device.held(by: MergingMPStorageForum.created) == Items(3))
    }
}
