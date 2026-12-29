// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import Testing
@testable import HFRModels

/// `MPStorageMerge.rebase` (#1160): local edits moved to a document that never saw the one they were made on.
@Suite struct MPStorageRebaseTests {
    private static let stamp = MPStorageFixtures.stamp(1_860_000_000)

    /// A document whose `0.1` entry holds these raw list items.
    private static func document(
        blocked: String = "", bookmarks: String = "", flags: String = "", tombstones: String = "", extra: String = ""
    ) throws -> MPStorageDocument {
        try MPStorageCodec.decode("""
        {"data":[{"version":"0.1","blacklist":{"list":[\(blocked)],"tombstones":[\(tombstones)]},\
        "bookmarks":{"list":[\(bookmarks)]},"mpFlags":{"list":[\(flags)]}\(extra)}]}
        """)
    }

    private static func pseudo(_ name: String, at date: Int? = 1_000) -> String {
        let created = date.map { #""createDate":\#($0),"# } ?? ""
        return #"{\#(created)"username":"\#(name)"}"#
    }

    private static func bookmark(_ label: String, at date: Int = 1_000) -> String {
        #"{"createDate":\#(date),"post":1,"author":"user9","numreponse":5,"cat":"13","label":"\#(label)"}"#
    }

    private static func rebase(
        _ ours: MPStorageDocument, from ancestor: MPStorageDocument?, onto theirs: MPStorageDocument
    ) throws -> (entry: MPStorageEntry, result: MPStorageMergeResult) {
        let result = try MPStorageMerge.rebase(ours, from: ancestor, onto: theirs, stamp: stamp)
        return (result.document.primary, result)
    }

    @Test func whatTheOtherDocumentLacksIsKept() throws {
        let raw = #"{"weird":true}"#
        let ours = try Self.document(
            blocked: Self.pseudo("user1"), bookmarks: Self.bookmark("a") + "," + raw, flags: #"{"post":7,"page":3}"#,
            extra: #","other":{"k":1}"#
        )
        let (entry, result) = try Self.rebase(ours, from: ours, onto: try Self.document())
        #expect(result.needsWrite && result.conflicts.isEmpty)
        #expect(entry.blocklist?.list == ours.primary.blocklist?.list)
        #expect(entry.bookmarks?.list == ours.primary.bookmarks?.list)
        #expect(entry.bookmarks?.undecodableItems == [.object(["weird": .bool(true)])])
        #expect(entry.mpFlags?.list == ours.primary.mpFlags?.list)
        #expect(entry.extra == ours.primary.extra)
    }

    /// Removed here: the pseudo in any case, however the other document dates it, as long as it is not dated later.
    @Test(arguments: [("user1", 1_000), ("USER1", 1_000), ("user1", 500)])
    func aRemovedPseudoLeavesTheOtherDocument(name: String, date: Int) throws {
        let (entry, result) = try Self.rebase(
            try Self.document(blocked: Self.pseudo("user2")),
            from: try Self.document(blocked: Self.pseudo("user1") + "," + Self.pseudo("user2")),
            onto: try Self.document(blocked: Self.pseudo(name, at: date) + "," + Self.pseudo("user3"))
        )
        #expect(entry.blocklist?.list.map(\.username) == ["user2", "user3"])
        #expect(result.conflicts.isEmpty)
    }

    /// Dated later, or undated: perhaps blocked again elsewhere since. Never lost, and reported.
    @Test(arguments: [2_000, nil])
    func aPseudoPerhapsBlockedAgainElsewhereIsKept(date: Int?) throws {
        let (entry, result) = try Self.rebase(
            try Self.document(), from: try Self.document(blocked: Self.pseudo("user1")),
            onto: try Self.document(blocked: Self.pseudo("user1", at: date))
        )
        #expect(entry.blocklist?.list.map(\.username) == ["user1"])
        #expect(result.conflicts.map(\.kind) == [.changedAndDeleted])
    }

    @Test(arguments: [("a", 1_000, false), ("a", 500, false), ("a", 2_000, true), ("b", 1_000, true)])
    func aRemovedBookmarkLeavesUnlessTheOtherDocumentChangedIt(label: String, date: Int, isKept: Bool) throws {
        let (entry, _) = try Self.rebase(
            try Self.document(), from: try Self.document(bookmarks: Self.bookmark("a")),
            onto: try Self.document(bookmarks: Self.bookmark(label, at: date))
        )
        #expect(entry.bookmarks?.list.map(\.label) == (isKept ? [label] : []))
    }

    @Test(arguments: [(3, false), (4, true)])
    func aRemovedFlagLeavesUnlessTheOtherDocumentMovedIt(page: Int, isKept: Bool) throws {
        let (entry, _) = try Self.rebase(
            try Self.document(), from: try Self.document(flags: #"{"post":7,"page":3}"#),
            onto: try Self.document(flags: #"{"post":7,"page":\#(page)}"#)
        )
        #expect(entry.mpFlags?.list.map(\.page) == (isKept ? [page] : []))
    }

    /// Not moved here since the ancestor: the further of the two positions, page then message (#1206); on a tie, the other
    /// document's copy. Moved here and there: the further one too. An edit within one page holds against the ancestor's own copy.
    @Test(arguments: [
        ((5, 50), (5, 50), (2, 20), (5, 50)), ((5, 50), (5, 50), (5, 40), (5, 50)), ((5, 50), (5, 50), (8, 80), (8, 80)),
        ((6, 60), (5, 50), (2, 20), (6, 60)), ((6, 60), (5, 50), (8, 80), (8, 80)), ((5, 40), (5, 50), (5, 50), (5, 40))
    ])
    func aReadPositionNeverMovesBack(ours: (Int, Int), base: (Int, Int), theirs: (Int, Int), expected: (Int, Int)) throws {
        func flagged(_ position: (Int, Int), _ extra: String = "") throws -> MPStorageDocument {
            try Self.document(flags: #"{"post":7,"page":\#(position.0),"href":"t\#(position.1)"\#(extra)}"#)
        }
        let (entry, _) = try Self.rebase(try flagged(ours), from: try flagged(base), onto: try flagged(theirs))
        #expect(entry.mpFlags?.list.map(\.page) == [expected.0])
        #expect(entry.mpFlags?.list.map(\.messageNumber) == [expected.1])
        let tied = try flagged(base, #","seen":"x""#)
        #expect(try Self.rebase(try flagged(base), from: try flagged(base), onto: tied).entry.mpFlags?.list == tied.primary.mpFlags?.list)
    }

    /// In the thread the base was read from, an earlier position is a change made there: it still wins over a flag not moved here.
    @Test func theSameThreadMergeKeepsTheForumsPosition() throws {
        let base = try Self.document(flags: #"{"post":7,"page":5}"#)
        // An edit elsewhere in the section, so that the items are merged one by one.
        let ours = try Self.document(flags: #"{"post":8,"page":1},{"post":7,"page":5}"#)
        let theirs = try Self.document(flags: #"{"post":7,"page":2}"#)
        let result = try MPStorageMerge.merge(base: base, ours: ours, theirs: theirs, stamp: Self.stamp)
        #expect(result.document.primary.mpFlags?.list.map(\.page) == [1, 2])
    }

    /// Changed here, not removed: the local edit holds; not changed here, the other document's copy does.
    @Test(arguments: [("mine", "a", "mine"), ("a", "theirs", "theirs"), ("mine", "theirs", "mine")])
    func aChangedItemFollowsTheSideThatChangedIt(ours: String, theirs: String, expected: String) throws {
        let (entry, _) = try Self.rebase(
            try Self.document(bookmarks: Self.bookmark(ours)), from: try Self.document(bookmarks: Self.bookmark("a")),
            onto: try Self.document(bookmarks: Self.bookmark(theirs))
        )
        #expect(entry.bookmarks?.list.map(\.label) == [expected])
    }

    /// A deletion dated here removes an older item even when its copy differs; a later one stays.
    @Test(arguments: [(2_000, false), (4_000, true)])
    func aDatedDeletionHereIsHonoured(created: Int, isKept: Bool) throws {
        let (entry, _) = try Self.rebase(
            try Self.document(tombstones: #"{"id":"user1","deleteDate":3000}"#),
            from: try Self.document(blocked: Self.pseudo("user1")),
            onto: try Self.document(blocked: Self.pseudo("user1", at: created))
        )
        #expect(entry.blocklist?.list.map(\.username) == (isKept ? ["user1"] : []))
    }

    @Test func withoutAnAncestorBothSidesAreKept() throws {
        let (entry, _) = try Self.rebase(
            try Self.document(blocked: Self.pseudo("user2")), from: nil, onto: try Self.document(blocked: Self.pseudo("user1"))
        )
        #expect(entry.blocklist?.list.map(\.username) == ["user2", "user1"])
    }
}
