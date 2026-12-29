// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
@testable import HFRClient

/// A forum side in memory that keeps its threads' documents and saves with the real LOT-062 merge, as LOT-052's transport
/// does: a test reads what a thread ends up holding, not only what was sent. No session, so no request.
actor MergingMPStorageForum: MPStorageRemote {
    /// The thread `create` makes when the MP list shows none.
    static let created = 42

    private var texts: [Int: String] = [:]
    /// The storage thread the account's MP list shows.
    private var listed: Int?
    private var failsReads = false
    private var failsSaves = false
    private var textAtNextSave: String?
    private(set) var writes = 0

    init(thread: Int? = nil, holding document: MPStorageDocument? = nil) throws {
        listed = thread
        if let thread, let document { texts[thread] = try MPStorageCodec.encodeForWriting(document) }
    }

    /// The list shows `thread`, whose message is `text` as it stands, one this app would not write included.
    init(thread: Int, text: String) {
        listed = thread
        texts[thread] = text
    }

    /// The list shows `thread` from now on (nil: none); `document` replaces what it holds.
    func show(_ thread: Int?, holding document: MPStorageDocument? = nil) throws {
        listed = thread
        if let thread, let document { texts[thread] = try MPStorageCodec.encodeForWriting(document) }
    }

    /// The list shows `thread`, whose message is now `text` as it stands (`init(thread:text:)`).
    func show(_ thread: Int, text: String) {
        listed = thread
        texts[thread] = text
    }

    func fail(reads: Bool = false, saves: Bool = false) { (failsReads, failsSaves) = (reads, saves) }

    /// Another client writes `text` between the next save's read and its write.
    func replaceAtNextSave(with text: String) { textAtNextSave = text }

    /// What `thread` holds.
    func document(of thread: Int) throws -> MPStorageDocument? { try texts[thread].map(MPStorageCodec.decode) }

    func findThread() async throws(MPStorageTransportError) -> Int? { listed }

    func read(post: Int) async throws(MPStorageTransportError) -> MPStorageSnapshot {
        guard post == listed else { throw .notAddressed }
        guard !failsReads else { throw .network(.offline) }
        return try snapshot(of: post)
    }

    func save(
        _ ours: MPStorageDocument, base: MPStorageDocument?, at location: MPStorageLocation, stamp: MPStorageStamp
    ) async throws(MPStorageTransportError) -> MPStorageSaveResult {
        guard !failsSaves else { throw .network(.offline) }
        if let text = textAtNextSave { (texts[location.post], textAtNextSave) = (text, nil) }
        let theirs = try snapshot(of: location.post)
        do {
            let merged = try MPStorageMerge.merge(base: base, ours: ours, theirs: theirs.document, stamp: stamp)
            if merged.needsWrite {
                texts[location.post] = try MPStorageCodec.encodeForWriting(merged.document)
                writes += 1
            }
            return MPStorageSaveResult(
                snapshot: try snapshot(of: location.post), conflicts: merged.conflicts, wrote: merged.needsWrite
            )
        } catch {
            throw MPStorageTransport.documentError(error)
        }
    }

    func create(stamp: MPStorageStamp) async throws(MPStorageTransportError) -> MPStorageCreation {
        if let listed { return .existing(try snapshot(of: listed)) }
        listed = Self.created
        texts[Self.created] = try? MPStorageCodec.encodeForWriting(MPStorageTransport.emptyDocument(stamp: stamp))
        return .created(try snapshot(of: Self.created))
    }

    private func snapshot(of post: Int) throws(MPStorageTransportError) -> MPStorageSnapshot {
        guard let text = texts[post], let document = try? MPStorageCodec.decode(text) else { throw .invalidDocument }
        return MPStorageSnapshot(location: MPStorageSyncFixture.location(post), text: text, document: document, namesRecipient: true)
    }
}
