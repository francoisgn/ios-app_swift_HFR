// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRNetwork

/// What the device keeps of one account's MPStorage document, as the sync loop sees it (LOT-130). The app stores it
/// device-only (HFRStorage's `MPStorageCopyStore`); the texts hold member pseudos.
public struct MPStorageSyncCopy: Sendable, Hashable {
    /// The storage thread's id; nil until found.
    public var post: Int?
    /// The thread proven to be sent to the storage recipient, by its MP list row or its edit form (#1260). A cached `post` that
    /// differs (nil in a copy an earlier version stored) is read, but nothing is written to it until it is proven.
    public var confirmedPost: Int?
    /// The document text last read or written: the merge base (LOT-062).
    public var base: String?
    /// The thread `base` was read from, apart from `post`, where the thread is now (#1160); nil without a base, in a copy an
    /// earlier version stored, and once that thread lost its `0.1` entry (#1219): the base then only tells what was removed here.
    public var basePost: Int?
    /// The document text with local edits not yet written; nil when there are none.
    public var pending: String?
    /// The last successful read or write.
    public var lastSync: Date?
    /// The last search of the MP list that found no thread or stopped at its page limit (#1395): it throttles the next search.
    public var lastSearch: Date?
    /// What `lastSearch` ended with, given again until the next one (#1260). Store it (its raw value) with the date: without it a
    /// relaunch walks the list again.
    public var lastMiss: MPStorageSearchMiss?

    /// Creates an empty copy.
    public init() {}

    /// Creates a copy. `confirmedPost` and `basePost` have no default, so that an adapter that does not store them does not
    /// compile (#1160, #1260).
    public init(
        post: Int? = nil, confirmedPost: Int?, base: String? = nil, basePost: Int?, pending: String? = nil,
        lastSync: Date? = nil, lastSearch: Date? = nil, lastMiss: MPStorageSearchMiss? = nil
    ) {
        self.post = post
        self.confirmedPost = confirmedPost
        self.base = base
        self.basePost = basePost
        self.pending = pending
        self.lastSync = lastSync
        self.lastSearch = lastSearch
        self.lastMiss = lastMiss
    }

    /// The document the app shows: the local edits, else the last copy read; nil before the first read.
    public var currentText: String? { pending ?? base }
}

/// Where the sync loop keeps its copy (the app's adapter over HFRStorage).
public protocol MPStorageSyncPersistence: Sendable {
    /// The stored copy; an empty copy when none is stored.
    /// - Throws: `storage` when the stored data cannot be read.
    func load() async throws(MPStorageSyncError) -> MPStorageSyncCopy
    /// Replaces the stored copy.
    /// - Throws: `storage` when it cannot be saved.
    func save(_ copy: MPStorageSyncCopy) async throws(MPStorageSyncError)
}

/// The forum side of the sync loop: LOT-052's transport in the account's session (`LiveMPStorageRemote`).
public protocol MPStorageRemote: Sendable {
    /// The storage thread's id, or nil when the MP list ends without it. Only a thread proven to be sent to the storage
    /// recipient is returned (#1260): the sync loop writes to it.
    func findThread() async throws(MPStorageTransportError) -> Int?
    /// The same search, with what it says of the threads it does not return. The default knows only what `findThread` answers.
    func searchThread() async -> MPStorageSearchResult
    /// The document of thread `post`; `otherRecipient` when its form names someone else than the storage recipient,
    /// `invalidDocument` when it names the recipient and the text is not a document, `unprovenDocument` when it names nobody.
    func read(post: Int) async throws(MPStorageTransportError) -> MPStorageSnapshot
    /// Merges and writes `ours`, then reads it back.
    func save(
        _ ours: MPStorageDocument, base: MPStorageDocument?, at location: MPStorageLocation, stamp: MPStorageStamp
    ) async throws(MPStorageTransportError) -> MPStorageSaveResult
    /// Creates the thread unless one exists.
    func create(stamp: MPStorageStamp) async throws(MPStorageTransportError) -> MPStorageCreation
    /// Creates the thread without searching the MP list first: the caller's own search found none seconds ago (#1395).
    /// The search after the creation stays. The default is `create(stamp:)`, which searches.
    func createAfterFreshSearch(stamp: MPStorageStamp) async throws(MPStorageTransportError) -> MPStorageCreation
}

extension MPStorageRemote {
    /// `findThread`'s answer, with nothing on the threads left out.
    public func searchThread() async -> MPStorageSearchResult {
        do throws(MPStorageTransportError) {
            return MPStorageSearchResult(thread: try await findThread())
        } catch {
            return MPStorageSearchResult(failure: error)
        }
    }

    /// A remote with no cheaper path searches as `create(stamp:)` does.
    public func createAfterFreshSearch(stamp: MPStorageStamp) async throws(MPStorageTransportError) -> MPStorageCreation {
        try await create(stamp: stamp)
    }
}

/// `MPStorageTransport` in the session of the account whose storage it is.
public struct LiveMPStorageRemote: MPStorageRemote {
    private let session: HFRSession
    private let transport = MPStorageTransport()

    /// Creates the remote over the account's session.
    public init(session: HFRSession) {
        self.session = session
    }

    /// See `MPStorageTransport.findThread(in:)`.
    public func findThread() async throws(MPStorageTransportError) -> Int? {
        try await transport.findThread(in: session)
    }

    /// See `MPStorageTransport.searchThread(in:)`.
    public func searchThread() async -> MPStorageSearchResult {
        await transport.searchThread(in: session)
    }

    /// See `MPStorageTransport.read(post:in:)`.
    public func read(post: Int) async throws(MPStorageTransportError) -> MPStorageSnapshot {
        try await transport.read(post: post, in: session)
    }

    /// See `MPStorageTransport.save(_:base:at:stamp:in:)`.
    public func save(
        _ ours: MPStorageDocument, base: MPStorageDocument?, at location: MPStorageLocation, stamp: MPStorageStamp
    ) async throws(MPStorageTransportError) -> MPStorageSaveResult {
        try await transport.save(ours, base: base, at: location, stamp: stamp, in: session)
    }

    /// See `MPStorageTransport.create(stamp:in:)`.
    public func create(stamp: MPStorageStamp) async throws(MPStorageTransportError) -> MPStorageCreation {
        try await transport.create(stamp: stamp, in: session)
    }

    /// See `MPStorageTransport.create(stamp:searching:in:)`.
    public func createAfterFreshSearch(stamp: MPStorageStamp) async throws(MPStorageTransportError) -> MPStorageCreation {
        try await transport.create(stamp: stamp, searching: false, in: session)
    }
}

/// Why a sync call failed (LOT-130). A failure never drops the local edits.
public enum MPStorageSyncError: Error, Sendable, Equatable {
    /// The forum exchange failed (LOT-052; `posting(.unconfirmed)` and `notVerified` may have written).
    case transport(MPStorageTransportError)
    /// The device copy could not be read or saved.
    case storage(reason: String)
    /// No document was read yet: an edit needs a base to merge with.
    case notLoaded
    /// The stored copy is not a readable document.
    case unreadableCopy
    /// The edit or the edited document is refused (no `0.1` entry, a non-BMP character, too large): nothing was stored.
    case document(MPStorageError)
}

/// The result of `MPStorageSync.detect`.
public enum MPStorageDetection: Sendable, Equatable {
    /// The account has a storage thread; its document is now the device copy, unless local edits wait or it has no `0.1` entry
    /// while the copy has one (#1219).
    case found
    /// The MP list ends without a storage thread.
    case notFound
}

/// The result of `MPStorageSync.sync`.
public enum MPStorageSyncOutcome: Sendable, Equatable {
    /// The copy is the forum's; `wrote` when local edits were written. A thread not proven yet is only read (`confirmedPost`).
    case synced(wrote: Bool)
    /// The account has no storage thread (deleted elsewhere), by a search less than `MPStorageSync.searchInterval` old: nothing
    /// was written.
    case noThread
}
