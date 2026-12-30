// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
// Logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn

import Foundation
import HFRModels

/// One account's MPStorage sync loop (LOT-130, ADR 0013 §2, §4, §7): the device copy is the read model, edits are local
/// first and written on the next sync, a remote read becomes the merge base, and a failure never drops a local edit.
///
/// It never reads the account's sync state: the app calls `sync` and `edit` only while the state is `on`, `detect` while it
/// is `unasked`, and `create` once the member agreed. Calls run one at a time, in the order they were made, so an edit
/// never lands inside a sync's read-merge-write; each call saves the copy once, before it returns or throws.
public actor MPStorageSync {
    let remote: any MPStorageRemote
    private let persistence: any MPStorageSyncPersistence
    private let sourceName: String
    /// How long a search that found no thread counts as fresh for `create`, in seconds. Only a `.notFound` counts, never a
    /// walk that hit its limit (the thread may exist past it): `lastSearch` holds both, `notFoundAt` only the first.
    static let freshSearchWindow: TimeInterval = 120
    /// How long a search that found no thread, or hit its limit, is trusted before `sync` walks the MP list again, in seconds:
    /// a sync follows every edit, and a walk can cost 50 pages (#1260).
    public static let searchInterval: TimeInterval = 86_400
    /// When this loop's last `detect` ended `.notFound`; in memory only, so a restart searches again.
    private var notFoundAt: Date?
    /// The last call queued; the next one waits for it.
    private var tail: Task<Void, Never>?
    /// Calls entered and not returned yet, the running one included: a test waits until a call is queued behind another
    /// instead of guessing a delay (#1194).
    private(set) var callsInFlight = 0

    /// Creates the loop over the forum side and the device copy. `sourceName` is stamped on what this app writes.
    public init(
        remote: any MPStorageRemote, persistence: any MPStorageSyncPersistence,
        sourceName: String = MPStorageStamp.legacySourceName
    ) {
        self.remote = remote
        self.persistence = persistence
        self.sourceName = sourceName
    }

    // MARK: Reading

    /// The device copy, after the calls already queued.
    public func copy() async throws(MPStorageSyncError) -> MPStorageSyncCopy {
        try await serialized { sync throws(MPStorageSyncError) in try await sync.persistence.load() }
    }

    /// The document the app shows (`MPStorageSyncCopy.currentText`), decoded; nil before the first read.
    /// - Throws: `unreadableCopy` when the stored text is not a document, and the copy's `storage` errors.
    public func document() async throws(MPStorageSyncError) -> MPStorageDocument? {
        try Self.decode(try await copy().currentText)
    }

    /// The `mpFlags` item of conversation `post` in `document` (legacy `getUrlFlagForTopidId:`, `MPStorage.m:527-565` @
    /// 87fe0d1c): the writable entry's, the first with that number.
    nonisolated public static func flag(forThread post: Int, in document: MPStorageDocument) -> MPStorageMPFlag? {
        guard let index = document.writableEntryIndex else { return nil }
        return document.data[index].mpFlags?.list.first { $0.topic == post }
    }

    // MARK: Calls

    /// Looks for the account's storage thread without writing anything (ADR 0013 §7, "found → on"): the cached thread
    /// first, then the MP list. Found, its document becomes the copy's base (unless local edits wait, which keep theirs, or
    /// the device's document came from another thread: it then waits as edits, `carryOver(_:to:)`); not found, `lastSearch`
    /// is `now`. A search that stops at its limit throws `searchLimitReached` and dates `lastSearch` too (the next start
    /// waits `searchInterval`), but stores no thread and does not count as "not found" for `create`. It always searches when the
    /// cached thread does not settle it. A cached thread that nothing proves nor disproves is `.found`: it is read, and the next
    /// `sync` says why an edit cannot be written (#1260).
    /// A document without a `0.1` entry leaves what the device holds and `lastSync` as they are (#1219): still `.found`, and the
    /// next `sync` fails.
    /// - Throws: `recipientNotProven` instead of `.notFound` beside a message left out: there is nothing to offer to create.
    public func detect(now: Date) async throws(MPStorageSyncError) -> MPStorageDetection {
        try await serialized { sync throws(MPStorageSyncError) in try await sync.performDetect(now: now) }
    }

    /// Reads the forum copy and writes the local edits, merged (LOT-052). See the type's rules.
    ///
    /// Nothing is written to a thread until it is proven to be sent to the storage recipient: with an edit waiting, the call
    /// throws what kept the proof away, and the edit stays (#1260). A search that found nothing is not run again within
    /// `searchInterval`: the call gives its answer again. `searchesAgain` runs it: the member asked.
    /// - Throws: `transport(.document(.noWritableEntry))` when the thread's document has no `0.1` entry and the device holds
    ///   one, edited or not: the device keeps what it holds, and unites it with the next document that has an entry, the same
    ///   thread's or a new one's (#1219).
    public func sync(now: Date, searchesAgain: Bool = false) async throws(MPStorageSyncError) -> MPStorageSyncOutcome {
        try await serialized { sync throws(MPStorageSyncError) in
            try await sync.performSync(now: now, searchesAgain: searchesAgain)
        }
    }

    /// Creates the storage thread (the member agreed), unless one exists, then writes the pending edits if any: a new thread
    /// also gets the document the device held. Nothing is created beside a cached thread that is not proven wrong, nor beside a
    /// message of the account left out of the search (`recipientNotProven`): a second thread would settle neither (#1260). Throws
    /// as `sync` does when the thread that exists has no `0.1` entry.
    public func create(now: Date) async throws(MPStorageSyncError) {
        try await serialized { sync throws(MPStorageSyncError) in try await sync.performCreate(now: now) }
    }

    /// Applies `change` (a LOT-062 edit) to the document the app shows and stores the result as the pending edits;
    /// nothing is sent (call `sync`). Returns false, and stores nothing, when `change` changed nothing.
    /// - Throws: `notLoaded` before the first read, `document` when the edit or the edited document is refused.
    public func edit(
        now: Date, _ change: @escaping @Sendable (inout MPStorageDocument, MPStorageStamp) throws -> Bool
    ) async throws(MPStorageSyncError) -> Bool {
        try await serialized { sync throws(MPStorageSyncError) in try await sync.performEdit(now: now, change) }
    }

    // MARK: Steps

    private func performDetect(now: Date) async throws(MPStorageSyncError) -> MPStorageDetection {
        var copy = try await persistence.load()
        notFoundAt = nil
        do throws(MPStorageSyncError) {
            guard let located = try await locate(&copy, now: now, searchesAgain: true) else {
                try await persistence.save(copy)
                notFoundAt = now
                return .notFound
            }
            let snapshot = located.snapshot
            copy.recognise(snapshot)
            if Self.refuses(snapshot, for: copy) {
                // The thread is there, and the next `sync` says what is wrong with it.
                Self.distrustBase(of: &copy)
            } else if located.doubt == nil || !copy.holdsUnsentItems(for: snapshot) {
                // In doubt, what the device holds stays as it is: the next `sync` says why it cannot be sent.
                adopt(snapshot, into: &copy, now: now)
            }
            try await persistence.save(copy)
            return .found
        } catch {
            throw await failing(error, keeping: copy)
        }
    }

    private func performSync(now: Date, searchesAgain: Bool = false) async throws(MPStorageSyncError) -> MPStorageSyncOutcome {
        var copy = try await persistence.load()
        do throws(MPStorageSyncError) {
            guard let located = try await locate(&copy, now: now, searchesAgain: searchesAgain) else {
                try await persistence.save(copy)
                return .noThread
            }
            let snapshot = located.snapshot
            copy.recognise(snapshot)
            guard !Self.refuses(snapshot, for: copy) else { throw .transport(.document(.noWritableEntry)) }
            // The last gate before a write: a thread in doubt is read, never written to (#1260).
            if let doubt = located.doubt, copy.holdsUnsentItems(for: snapshot) { throw .transport(doubt) }
            var wrote = false
            Self.carryOver(&copy, to: snapshot.location.post)
            if let pendingText = copy.pending {
                guard let ours = try Self.decode(pendingText) else { throw .unreadableCopy }
                let base = try? Self.decode(copy.base)
                let result = if copy.basePost == snapshot.location.post {
                    try await write(ours, base: base, at: snapshot.location, now: now)
                } else {
                    // Not stored: a write that fails leaves the edits and their own base, and the next sync moves them again.
                    try await write(
                        try rebase(ours, from: base, onto: snapshot.document, now: now), base: snapshot.document,
                        at: snapshot.location, now: now
                    )
                }
                wrote = result.wrote
                copy.base = result.snapshot.text
                copy.basePost = snapshot.location.post
                copy.pending = nil
                copy.lastSync = now
            } else {
                adopt(snapshot, into: &copy, now: now)
            }
            try await persistence.save(copy)
            return .synced(wrote: wrote)
        } catch {
            throw await failing(error, keeping: copy)
        }
    }

    private func performCreate(now: Date) async throws(MPStorageSyncError) {
        var copy = try await persistence.load()
        do throws(MPStorageSyncError) {
            let snapshot = try await createdOrFound(&copy, now: now)
            // `create` returns a thread its search found, so it is proven like one `locate` finds.
            copy.settle(on: snapshot.location.post)
            guard !Self.refuses(snapshot, for: copy) else { throw .transport(.document(.noWritableEntry)) }
            adopt(snapshot, into: &copy, now: now)
            try await persistence.save(copy)
        } catch {
            throw await failing(error, keeping: copy)
        }
        if copy.pending != nil { _ = try await performSync(now: now) }
    }

    /// The thread `create` made or found. A cached thread is settled by a search first, which throws rather than let a second
    /// thread be created beside it.
    private func createdOrFound(
        _ copy: inout MPStorageSyncCopy, now: Date
    ) async throws(MPStorageSyncError) -> MPStorageSnapshot {
        // A search that found nothing seconds ago is not repeated before the POST; the one after it stays (#1395).
        // A thread another device creates inside the window is posted over, as legacy's alert-then-POST does
        // (`MPStorage.m:88-110` @ 87fe0d1c, no time bound).
        var searched = notFoundAt.map { (0...Self.freshSearchWindow).contains(now.timeIntervalSince($0)) } == true
        notFoundAt = nil
        if copy.post != nil {
            if let located = try await locate(&copy, now: now, searchesAgain: true) {
                if let doubt = located.doubt { throw .transport(doubt) }
                return located.snapshot
            }
            searched = true
        }
        do throws(MPStorageTransportError) {
            let creation = searched
                ? try await remote.createAfterFreshSearch(stamp: stamp(now)) : try await remote.create(stamp: stamp(now))
            return creation.snapshot
        } catch {
            copy.noteSearch(endedWith: error, now: now)
            throw .transport(error)
        }
    }

    private func performEdit(
        now: Date, _ change: (inout MPStorageDocument, MPStorageStamp) throws -> Bool
    ) async throws(MPStorageSyncError) -> Bool {
        var copy = try await persistence.load()
        guard let current = try Self.decode(copy.currentText) else { throw .notLoaded }
        var edited = current
        let text: String
        do {
            guard try change(&edited, stamp(now)) else { return false }
            text = try MPStorageCodec.encodeForWriting(edited)
        } catch let error as MPStorageError {
            throw .document(error)
        } catch {
            throw .unreadableCopy
        }
        copy.pending = text
        try await persistence.save(copy)
        return true
    }

    /// The local edits, moved from the thread they were made on to the document of another one.
    private func rebase(
        _ ours: MPStorageDocument, from base: MPStorageDocument?, onto theirs: MPStorageDocument, now: Date
    ) throws(MPStorageSyncError) -> MPStorageDocument {
        do {
            return try MPStorageMerge.rebase(ours, from: base, onto: theirs, stamp: stamp(now)).document
        } catch {
            throw .transport(MPStorageTransport.documentError(error))
        }
    }

    /// LOT-052's save; a concurrent write between its merge and its read-back (`notVerified(readBack: nil)`) is merged
    /// once more with the copy stored then.
    private func write(
        _ ours: MPStorageDocument, base: MPStorageDocument?, at location: MPStorageLocation, now: Date
    ) async throws(MPStorageSyncError) -> MPStorageSaveResult {
        do throws(MPStorageTransportError) {
            do throws(MPStorageTransportError) {
                return try await remote.save(ours, base: base, at: location, stamp: stamp(now))
            } catch .notVerified(readBack: nil) {
                return try await remote.save(ours, base: base, at: location, stamp: stamp(now))
            }
        } catch {
            throw .transport(error)
        }
    }

    /// A base says nothing about another thread than its own: merged against it, every item the other thread lacks would read
    /// as deleted there, and leave the device (#1160). So before `copy` meets thread `post`, a document read from another
    /// thread, or from one an earlier version did not record, becomes edits: the next write moves them to that thread
    /// (`MPStorageMerge.rebase`), which keeps the items of both sides. The base stays until then: it tells what was removed
    /// here, and its thread may come back. A base without a `0.1` entry holds nothing to carry, and could never be written.
    private static func carryOver(_ copy: inout MPStorageSyncCopy, to post: Int) {
        guard copy.basePost != post, copy.pending == nil, hasWritableEntry(copy.base) else { return }
        copy.pending = copy.base
    }

    /// Whether `text` is a document with a `0.1` entry: the only one that holds items this app shows.
    private static func hasWritableEntry(_ text: String?) -> Bool {
        (try? decode(text))?.writableEntryIndex != nil
    }

    /// Whether `copy` must not take the document read: it has no `0.1` entry, and the device holds one, in its base or in the
    /// edits waiting. The device would show nothing, and a new thread could not get the items back (#1219). A device whose
    /// copy has no entry, or that has no copy, has nothing to lose.
    private static func refuses(_ snapshot: MPStorageSnapshot, for copy: MPStorageSyncCopy) -> Bool {
        snapshot.document.writableEntryIndex == nil && (copy.pending != nil || hasWritableEntry(copy.base))
    }

    /// The thread lost its `0.1` entry: whoever writes one there again may never have seen the items, so the base is no
    /// ancestor of it, and what that document lacks was not removed. Without its thread the base becomes edits at the next
    /// sync (`carryOver`), which unites both sides, after a relaunch too (#1219). Another thread's base is not concerned.
    private static func distrustBase(of copy: inout MPStorageSyncCopy) {
        if copy.basePost == copy.post { copy.basePost = nil }
    }

    /// The forum copy read becomes the base, unless local edits wait: they were made on the stored base, which must stay
    /// their merge base until they are written. Never called with a document the copy `refuses`.
    private func adopt(_ snapshot: MPStorageSnapshot, into copy: inout MPStorageSyncCopy, now: Date) {
        copy.post = snapshot.location.post
        Self.carryOver(&copy, to: snapshot.location.post)
        if copy.pending == nil {
            copy.base = snapshot.text
            copy.basePost = snapshot.location.post
        }
        copy.lastSync = now
    }

    /// Saves what the failed call learnt (the thread id, a dated search, a thread without a `0.1` entry), then gives the call's
    /// error; a failed save is reported only when the call itself had no other error to give.
    private func failing(_ error: MPStorageSyncError, keeping copy: MPStorageSyncCopy) async -> MPStorageSyncError {
        if case .storage = error { return error }
        var copy = copy
        if case .transport(.document(.noWritableEntry)) = error { Self.distrustBase(of: &copy) }
        do {
            try await persistence.save(copy)
        } catch {
            // The call's own error says more.
        }
        return error
    }

    private func stamp(_ now: Date) -> MPStorageStamp {
        MPStorageStamp(sourceName: sourceName, date: now)
    }

    private static func decode(_ text: String?) throws(MPStorageSyncError) -> MPStorageDocument? {
        guard let text else { return nil }
        do {
            return try MPStorageCodec.decode(text)
        } catch {
            throw .unreadableCopy
        }
    }

    /// Runs `work` after every call queued before it, so calls never interleave across their suspension points.
    private func serialized<Value: Sendable>(
        _ work: @escaping @Sendable (MPStorageSync) async throws(MPStorageSyncError) -> Value
    ) async throws(MPStorageSyncError) -> Value {
        let previous = tail
        let task = Task { () async -> Result<Value, MPStorageSyncError> in
            await previous?.value
            do throws(MPStorageSyncError) {
                return .success(try await work(self))
            } catch {
                return .failure(error)
            }
        }
        tail = Task { _ = await task.value }
        callsInFlight += 1
        defer { callsInFlight -= 1 }
        return try await task.value.get()
    }
}
