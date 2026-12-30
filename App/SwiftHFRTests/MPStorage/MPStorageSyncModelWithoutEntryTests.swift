// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRStorage
@testable import SwiftHFR
import Testing

extension MPStorageSyncModelTests {
    @Test("#1219: a forum document without a 0.1 entry is said, once per call, and the flags stay")
    func aDocumentWithoutAnEntryIsSaidAndTheFlagsStay() async throws {
        let base = try Self.flagged([MPStorageMPFlag(topic: 31, pValue: "1", href: "t555", page: 2)])
        let copy = MPStorageCopy(post: 7, base: base, basePost: 7, lastSync: Self.now.addingTimeInterval(-60))
        let fixture = try await Self.make(thread: 7, state: .on, copy: copy, text: #"{"data":[]}"#)
        await fixture.model.start()
        await fixture.model.start()
        #expect(await fixture.remote.calls == [.read(7)])
        #expect(fixture.model.status == .failed("Le document du stockage MP sur le forum est illisible."))
        #expect(fixture.model.lastSync == copy.lastSync)
        #expect(fixture.model.flag(for: messageThread(31, group: true))?.href == "t555")
        // Kept, its base no longer an ancestor of what the thread holds next.
        var kept = copy
        kept.basePost = nil
        // The read proves the thread (#1260).
        kept.confirmedPost = 7
        #expect(await fixture.copies.copy(for: Self.account) == kept)
    }

    /// A device with nothing to lose took a document without a `0.1` entry: an edit has nowhere to go on it.
    private static func emptyHanded(thread: Int?, text: String) async throws -> Fixture {
        try await make(thread: thread, state: .on, copy: MPStorageCopy(post: 7, base: #"{"data":[]}"#, basePost: 7), text: text)
    }

    private static func block(on model: MPStorageSyncModel) async -> Bool {
        await model.edit(.ignoreList) { document, stamp in try document.addBlocklistEntry(username: "user9", stamp: stamp) }
    }

    @Test("#1219: an edit the device's copy cannot take reads the forum first: a repaired document takes it")
    func anEditIsMadeOnTheRepairedDocument() async throws {
        let fixture = try await Self.emptyHanded(thread: 7, text: FakeMPStorageRemote.emptyDocument)
        var merges = 0
        fixture.model.afterSync = { _, _ in merges += 1 }
        #expect(await Self.block(on: fixture.model))
        #expect(fixture.model.status == .idle)
        #expect(await fixture.remote.calls == [.read(7), .read(7), .save])
        #expect(fixture.model.document?.data.first?.blocklist?.list.map(\.username) == ["user9"])
        #expect(merges == 1)
    }

    @Test("#1219: the document read is merged even when the edit changes nothing on it")
    func theDocumentReadForAnEditIsMerged() async throws {
        let fixture = try await Self.emptyHanded(thread: 7, text: FakeMPStorageRemote.emptyDocument)
        var merges = 0
        fixture.model.afterSync = { _, _ in merges += 1 }
        let changed = await fixture.model.edit(.ignoreList) { document, stamp in
            try document.removeBlocklistEntry(username: "user9", stamp: stamp)
        }
        #expect(!changed)
        #expect(merges == 1)
    }

    @Test("#1219: the sentence of a refused edit says what the forum has now")
    func aRefusedEditSaysWhatTheForumHas() async throws {
        let broken = try await Self.emptyHanded(thread: 7, text: #"{"data":[]}"#)
        #expect(await Self.block(on: broken.model) == false)
        #expect(broken.model.status == .failed("Le document du stockage MP sur le forum est illisible."))
        #expect(await broken.remote.calls == [.read(7)])

        let deleted = try await Self.emptyHanded(thread: nil, text: #"{"data":[]}"#)
        #expect(await Self.block(on: deleted.model) == false)
        #expect(deleted.model.status == .failed("Le MP de stockage est introuvable."))

        let offline = try await Self.emptyHanded(thread: 7, text: #"{"data":[]}"#)
        await offline.remote.fail(with: .network(.offline))
        #expect(await Self.block(on: offline.model) == false)
        #expect(offline.model.status == .failed("Réseau indisponible : la synchronisation reprendra plus tard."))
    }
}
