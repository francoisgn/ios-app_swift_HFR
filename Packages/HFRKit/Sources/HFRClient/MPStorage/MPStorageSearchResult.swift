// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels

/// What a walk of the MP list says about the account's storage thread (#1260): more than its id, because a thread the device
/// already knows is given up only when something proves it wrong, and nothing is created beside a conversation left out.
public struct MPStorageSearchResult: Sendable, Equatable {
    /// The storage thread, proven to be sent to the storage recipient; nil when the walk showed none.
    public var thread: Int?
    /// The storage-subject threads whose row names someone else than the storage recipient, on the pages read.
    public var namingOthers: Set<Int>
    /// Whether the account itself sent a message with the storage subject that nothing shows to be with the storage recipient.
    public var leftOwnMessageOut: Bool
    /// Why the walk could not tell: its page limit, or a page or form that could not be read. Nil once `thread` is found, and
    /// when the list ended, all of it read.
    public var failure: MPStorageTransportError?

    /// Creates a result.
    public init(
        thread: Int? = nil, namingOthers: Set<Int> = [], leftOwnMessageOut: Bool = false, failure: MPStorageTransportError? = nil
    ) {
        self.thread = thread
        self.namingOthers = namingOthers
        self.leftOwnMessageOut = leftOwnMessageOut
        self.failure = failure
    }

    /// The thread, nil only when the whole list was read without it.
    /// - Throws: `failure`.
    public func found() throws(MPStorageTransportError) -> Int? {
        if let thread { return thread }
        if let failure { throw failure }
        return nil
    }
}

/// Why the last search gave no storage thread, kept beside its date (`MPStorageSyncCopy.lastSearch`): the MP list is not walked
/// again for a day, and the calls in between give the same answer (#1260). The raw value is stored on the device.
public enum MPStorageSearchMiss: String, Sendable, Hashable, CaseIterable {
    /// The list ended without the thread.
    case notFound
    /// The search stopped at its page limit.
    case limitReached
    /// A message of the account with the storage subject was left out: nothing shows it is with the storage recipient.
    case recipientNotProven
    /// HFR confirmed a creation that no search has shown since. Kept until a storage thread is found: another creation would
    /// only add a thread.
    case unseenCreation

    /// The error the calls give for it; nil for `notFound`, which is an answer.
    var error: MPStorageTransportError? {
        switch self {
        case .notFound: nil
        case .limitReached: .searchLimitReached(pages: MPStorageTransport.maximumListPages)
        case .recipientNotProven: .recipientNotProven
        case .unseenCreation: .notFoundAfterCreation
        }
    }
}

extension MPStorageSyncCopy {
    /// The answer of the last fruitless search, while it is less than `MPStorageSync.searchInterval` old.
    func recentMiss(now: Date) -> MPStorageSearchMiss? {
        guard let lastSearch, (0..<MPStorageSync.searchInterval).contains(now.timeIntervalSince(lastSearch)) else { return nil }
        return lastMiss
    }

    /// Dates a search that ended with `error` (nil: the list ended). A failure that says nothing of the list (network, an
    /// unreadable page) is not dated: the next call searches again.
    mutating func noteSearch(endedWith error: MPStorageTransportError?, now: Date) {
        let miss: MPStorageSearchMiss
        switch error {
        case nil: miss = .notFound
        case .searchLimitReached: miss = .limitReached
        case .recipientNotProven: miss = .recipientNotProven
        case .notFoundAfterCreation: miss = .unseenCreation
        default: return
        }
        lastSearch = now
        if lastMiss != .unseenCreation { lastMiss = miss }
    }

    /// `thread` is proven the storage thread: it is remembered, and the fruitless searches are forgotten.
    mutating func settle(on thread: Int) {
        (post, confirmedPost) = (thread, thread)
        (lastSearch, lastMiss) = (nil, nil)
    }

    /// The device already shows the very document of `snapshot`, whatever thread it read it from: there is nothing to carry over.
    mutating func recognise(_ snapshot: MPStorageSnapshot) {
        if pending == nil, base == snapshot.text { basePost = snapshot.location.post }
    }

    /// Whether the device holds something that a write would take to the thread of `snapshot`: an edit, or the document of
    /// another thread (`MPStorageSync.carryOver`).
    func holdsUnsentItems(for snapshot: MPStorageSnapshot) -> Bool {
        if pending != nil { return true }
        guard basePost != snapshot.location.post, let base else { return false }
        return (try? MPStorageCodec.decode(base))?.writableEntryIndex != nil
    }
}
