// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import Testing
@testable import HFRStorage

/// The device copies of the accounts' MPStorage documents (LOT-130).
@Suite struct MPStorageCopyStoreTests {
    static let copy = MPStorageCopy(
        post: 42, base: #"{"data":[]}"#, pending: nil, lastSync: Date(timeIntervalSince1970: 1_800_000_000)
    )

    @Test func copiesArePerAccountKey() async throws {
        let persistence = InMemorySmallStorePersistence<MPStorageCopyDocument>()
        let store = MPStorageCopyStore(persistence: persistence)
        #expect(await store.copy(for: "Alice") == MPStorageCopy())
        try await store.save(Self.copy, for: "Al\u{200B}ice")
        #expect(await store.copy(for: "ALICE") == Self.copy)
        #expect(await store.copy(for: "Bob") == MPStorageCopy())
        #expect(persistence.document?.accounts.keys.sorted() == ["alice"])
    }

    @Test func anEmptyAccountIsRefused() async {
        let store = MPStorageCopyStore(persistence: InMemorySmallStorePersistence<MPStorageCopyDocument>())
        await #expect(throws: SmallStoreError.emptyAccount) { try await store.save(Self.copy, for: "") }
    }

    @Test func aNewerFileIsNeverSavedOver() async {
        let newer = MPStorageCopyDocument(version: 2, accounts: ["alice": Self.copy])
        let persistence = InMemorySmallStorePersistence(newer)
        let store = MPStorageCopyStore(persistence: persistence)
        #expect(await store.copy(for: "Alice") == nil)
        #expect(await store.loadFailure() == .unsupportedVersion(2))
        await #expect(throws: SmallStoreError.unsupportedVersion(2)) { try await store.save(MPStorageCopy(), for: "Alice") }
        #expect(persistence.document == newer)
    }

    /// #1182: the way out of an unreadable file: the bytes are set aside as `.corrupt`, never deleted, and the store starts empty
    /// and writable.
    @Test func discardingUnreadableDataKeepsItAsideAndMakesTheStoreWritable() async throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory()).appending(path: "MPStorageCopyStoreTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: "copies.json")
        let garbage = Data("not json".utf8)
        try garbage.write(to: url)
        let persistence = FileSmallStorePersistence<MPStorageCopyDocument>(fileURL: url)
        let store = MPStorageCopyStore(persistence: persistence)
        #expect(await store.loadFailure() != nil)
        try await store.discardUnreadableData()
        #expect(await store.loadFailure() == nil)
        #expect(await store.copy(for: "Alice") == MPStorageCopy())
        try await store.save(Self.copy, for: "Alice")
        #expect(try Data(contentsOf: persistence.quarantineURL) == garbage)
        // A usable store is left alone.
        try await store.discardUnreadableData()
        #expect(await store.copy(for: "alice") == Self.copy)
    }

    @Test func theFileRoundTrips() async throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory()).appending(path: "MPStorageCopyStoreTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "copies.json")
        try await MPStorageCopyStore(persistence: FileSmallStorePersistence(fileURL: url)).save(Self.copy, for: "Alice")
        #expect(await MPStorageCopyStore(persistence: FileSmallStorePersistence(fileURL: url)).copy(for: "alice") == Self.copy)
    }

    /// `copies.json` as the versions before #1160 wrote it (dates in seconds since 2001), read by the store itself.
    @Test("#1160: a file of an earlier version still reads, with no thread recorded for its base")
    func aFileOfAnEarlierVersionStillReads() async throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory()).appending(path: "MPStorageCopyStoreTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: "copies.json")
        try Data(#"""
        {"accounts":{"alice":{"base":"{\"data\":[]}","lastSearch":800000001,"lastSync":800000000,"pending":"p","post":42},
        "bob":{"base":"b"}},"version":1}
        """#.utf8).write(to: url)
        let store = MPStorageCopyStore(persistence: FileSmallStorePersistence(fileURL: url))
        #expect(await store.copy(for: "Alice") == MPStorageCopy(
            post: 42, base: #"{"data":[]}"#, basePost: nil, pending: "p",
            lastSync: Date(timeIntervalSinceReferenceDate: 800_000_000), lastSearch: Date(timeIntervalSinceReferenceDate: 800_000_001)
        ))
        #expect(await store.copy(for: "Bob") == MPStorageCopy(base: "b"))
        #expect(await store.loadFailure() == nil)
    }

    /// The same format version: a new one would make an earlier version refuse the whole file after a downgrade.
    @Test("#1160, #1260: the thread of the base and the proven thread are stored without a new format version")
    func theThreadsAreStoredWithoutANewFormatVersion() async throws {
        let persistence = InMemorySmallStorePersistence<MPStorageCopyDocument>()
        let copy = MPStorageCopy(post: 42, confirmedPost: 41, base: "b", basePost: 7, pending: "p", lastMiss: "a later version's")
        try await MPStorageCopyStore(persistence: persistence).save(copy, for: "Alice")
        let document = try #require(persistence.document)
        let data = try JSONEncoder().encode(document)
        #expect(document.version == 1)
        #expect(try JSONDecoder().decode(MPStorageCopyDocument.self, from: data).accounts["alice"] == copy)
        #expect(String(bytes: data, encoding: .utf8)?.contains(#""basePost":7"#) == true)
        #expect(String(bytes: data, encoding: .utf8)?.contains(#""confirmedPost":41"#) == true)
    }
}
