// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRModels
import Testing
@testable import HFRParsing

/// Which storage-subject rows the storage search may open (#739): opening a thread marks it read (`R1203a` → `R1203c`), so
/// another member's row is never a candidate, and the account's own row stays one whatever name it shows for the recipient.
/// Every capture is user1's list, and aliases the recipient `MultiMP` per file (FIXTURES.md).
@Suite("MPStorage search candidates")
struct MPStorageCandidateTests {
    static let listURL = MPStoragePageParserTests.listURL
    static let storagePost = 3_157_083
    static let foreignPost = 3_209_728

    /// Every captured list with a storage row of the account, and the name the recipient has in it.
    static let captures = [
        ("R123a-mp-list-group-owner", "user115"), ("R13u1-mp-list-recipient-unread", "user117"),
        ("R13u1b-mp-list-recipient-after-owner-delete", "user118"), ("R333b-mp-list-p2-storage-row-first", "user3"),
        ("R336-mp-list-recipient-unread-before-reply", "user116"), ("R337-mp-list-recipient-unread-after-reply", "user115"),
        ("R338-mp-list-recipient-unread-after-second-reply", "user115"),
        ("R610a-mp-list-recipient-before-reply-older-row", "user108"),
        ("R610b-mp-list-recipient-after-reply-older-row", "user105"),
        ("R610c-mp-list-creator-after-non-creator-reply", "user114"),
        ("R610e-mp-list-group-creator-before-member-reply", "user112"),
        ("R610g-mp-list-group-creator-after-member-reply", "user113"),
        ("R95k-mp-list-recipient-after-thread-delete", "user112"),
        ("R1203a-mp-list-foreign-storage-row-unread", "user107"), ("R1203c-mp-list-foreign-storage-row-after-get", "user106")
    ]

    @Test("The account's thread is a candidate on every capture that holds it, by either sign alone; user2's never is",
          arguments: captures)
    func theAccountsThreadIsACandidate(capture: String, recipient: String) throws {
        let html = try Fixture.capture(capture)
        // By its author only: the row does not name `MultiMP`, as a renamed recipient's would not.
        let byAuthor = try MPStoragePageParser.findThread(in: html, pageURL: Self.listURL, account: "user1").candidates
        // By the recipient's name only.
        let byRecipient = try MPStoragePageParser.findThread(
            in: html, pageURL: Self.listURL, account: nil, recipient: recipient
        ).candidates
        for candidates in [byAuthor, byRecipient] {
            #expect(candidates.first == Self.storagePost)
            #expect(!candidates.contains(Self.foreignPost))
        }
        #expect(byAuthor == byRecipient)
    }

    @Test("Neither sign: no row is a candidate, so nothing is opened")
    func noSignNoCandidate() throws {
        let html = try Fixture.capture("R1203a-mp-list-foreign-storage-row-unread")
        #expect(try MPStoragePageParser.findThread(in: html, pageURL: Self.listURL).candidates.isEmpty)
        #expect(try MPStoragePageParser.findThread(in: html, pageURL: Self.listURL, account: "user9").candidates.isEmpty)
    }

    /// A one-to-one row; `R1203a`'s two rows are `(user2, 0, user2)` and `(MultiMP, 0, user1)` in these terms.
    static func row(with interlocutors: [String], replies: Int, last: String?, group: Bool = false) -> PrivateMessageThread {
        let path = "/forum2.php?config=hfr.inc&cat=prive&post=1&page=1"
        return PrivateMessageThread(
            summary: TopicSummary(
                topicID: TopicID(category: .privateMessages, topic: 1), title: MPStorageDocument.subject, path: path,
                repliesCount: replies, lastPost: last.map { LastPost(author: $0, path: path) },
                starterOrInterlocutors: interlocutors.first ?? ""
            ),
            interlocutors: interlocutors, isGroup: group
        )
    }

    @Test("A row naming the recipient alone, or whose only message is the account's, is a candidate", arguments: [
        row(with: ["MultiMP"], replies: 0, last: "user1"), row(with: ["multimp"], replies: 3, last: "MultiMP"),
        row(with: ["MultiMP"], replies: 0, last: nil), row(with: ["renamed"], replies: 0, last: "User1\u{200B}"),
        row(with: ["Profil supprimé"], replies: 0, last: "user1"), row(with: [], replies: 0, last: "user1")
    ])
    func accountRows(_ row: PrivateMessageThread) {
        #expect(MPStoragePageParser.mayBeAccountThread(row, account: "user1", recipient: "MultiMP"))
    }

    @Test("Another member's row is not one, answered by the account or not, from a deleted member, or with the recipient in a group",
          arguments: [
              row(with: ["user2"], replies: 0, last: "user2"), row(with: ["user2"], replies: 1, last: "user1"),
              row(with: ["user2"], replies: 0, last: nil), row(with: ["user2"], replies: 0, last: ""),
              row(with: ["Profil supprimé"], replies: 0, last: "user2"),
              row(with: ["MultiMP", "user2"], replies: 0, last: "user2", group: true)
          ])
    func foreignRows(_ row: PrivateMessageThread) {
        #expect(!MPStoragePageParser.mayBeAccountThread(row, account: "user1", recipient: "MultiMP"))
        #expect(!MPStoragePageParser.mayBeAccountThread(row, account: nil, recipient: "MultiMP"))
        #expect(!MPStoragePageParser.mayBeAccountThread(row, account: "", recipient: "MultiMP"))
    }

    @Test("The account is compared as `md_user` stores it, percent-encoded")
    func encodedAccountKey() {
        let row = Self.row(with: ["renamed"], replies: 0, last: "two words")
        #expect(MPStoragePageParser.mayBeAccountThread(row, account: "two%20words", recipient: "MultiMP"))
    }
}
