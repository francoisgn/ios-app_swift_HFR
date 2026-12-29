// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
// Logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn

import Foundation

/// An item of a list section, as the mutations and the merge see it.
public protocol MPStorageItem: Sendable, Hashable, Codable {
    /// Identity used to match the same item across copies of the document and in tombstones.
    var storageKey: String { get }
    /// Creation date when the wire shape has one; compared with tombstone dates.
    var storageDate: Date? { get }
    /// The copy a merge keeps when both sides changed the item differently, or nil for the default rule. In a
    /// `MPStorageMerge.rebase`, it also decides when this side changed nothing and the other document's copy differs.
    static func conflictWinner(mine: Self, other: Self) -> Self?
    /// Whether this copy, met in another document, says nothing `ancestor` did not: a removal of `ancestor` then covers it.
    func saysNothingNew(since ancestor: Self) -> Bool
}

extension MPStorageItem {
    /// No rule of its own: the merge's default applies.
    public static func conflictWinner(mine: Self, other: Self) -> Self? { nil }

    /// The same content.
    public func saysNothingNew(since ancestor: Self) -> Bool { self == ancestor }
}

/// Whether an item dated `date` was created no later than one dated `ancestor`: it is no re-creation of it. Unknown is no.
private func isNoLater(_ date: Date?, than ancestor: Date?) -> Bool {
    guard let date, let ancestor else { return false }
    return date <= ancestor
}

extension MPStorageBlocklistEntry: MPStorageItem {
    /// The pseudo lower-cased, as legacy compares it (`MPStorage.m:250, 293`).
    public var storageKey: String { username.lowercased() }
    /// `createDate`.
    public var storageDate: Date? { createdAt }

    /// The same pseudo in any case, blocked no later: each document may date the block itself.
    public func saysNothingNew(since ancestor: Self) -> Bool {
        self == ancestor
            || (storageKey == ancestor.storageKey && extra == ancestor.extra && isNoLater(createdAt, than: ancestor.createdAt))
    }
}

extension MPStorageBookmark: MPStorageItem {
    /// `cat-post-numreponse` (`numreponse` is unique per category only, E18).
    public var storageKey: String { id }
    /// `createDate`.
    public var storageDate: Date? { createdAt }

    /// The same bookmark, label included, made no later: each document may date it itself.
    public func saysNothingNew(since ancestor: Self) -> Bool {
        var redated = self
        redated.createdAt = ancestor.createdAt
        return self == ancestor || (redated == ancestor && isNoLater(createdAt, than: ancestor.createdAt))
    }
}

extension MPStorageMPFlag: MPStorageItem {
    /// The conversation number.
    public var storageKey: String { String(topic) }
    /// Flags carry no date in v0.1.
    public var storageDate: Date? { nil }

    /// The further position (page, then message; nil on a tie, so the merge's default rule applies): a read position only
    /// moves forward (legacy `pageToSave >= currentStoredPage`, `MessagesView.swift:3589-3590` @ 87fe0d1c), so a flag another
    /// client moved further is never taken back by an earlier page read here with a stale copy (#858).
    public static func conflictWinner(mine: MPStorageMPFlag, other: MPStorageMPFlag) -> MPStorageMPFlag? {
        let theirs = (other.page ?? -1, other.messageNumber ?? 0), ours = (mine.page ?? -1, mine.messageNumber ?? 0)
        if theirs == ours { return nil }
        return theirs > ours ? other : mine
    }
}
