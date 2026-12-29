// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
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
        let byAuthor = try MPStoragePageParser.findThread(in: html, pageURL: Self.listURL, account: "user1")
        // By the recipient's name only.
        let byRecipient = try MPStoragePageParser.findThread(in: html, pageURL: Self.listURL, account: nil, recipient: recipient)
        for candidates in [byAuthor.candidates, byRecipient.candidates] {
            #expect(candidates.first == Self.storagePost)
            #expect(!candidates.contains(Self.foreignPost))
        }
        #expect(byAuthor.candidates == byRecipient.candidates)
        // The author's sign alone is no proof that the thread is the storage (#1260).
        #expect(byAuthor.namingRecipient.isEmpty)
        #expect(byRecipient.namingRecipient == Set(byRecipient.candidates))
        // Every other storage row says who else it is with, candidate or not.
        #expect(byAuthor.namingOthers.isSuperset(of: byAuthor.candidates))
        #expect(byRecipient.namingOthers.isDisjoint(with: byRecipient.candidates))
    }

    @Test("A storage row names someone else, answered or not; one that names nobody proves nothing (#1260)")
    func rowsNamingOthers() throws {
        let html = try Fixture.capture("R1203a-mp-list-foreign-storage-row-unread")
        let search = try MPStoragePageParser.findThread(in: html, pageURL: Self.listURL, account: "user1", recipient: "user107")
        #expect(search.namingOthers == [Self.foreignPost])
        // Built in the test, never captured: the same page with the recipient's name left empty.
        let unnamed = html.replacing(">user107</a>", with: "></a>")
        let blank = try MPStoragePageParser.findThread(in: unnamed, pageURL: Self.listURL, account: "user1", recipient: "user107")
        #expect(blank.namingOthers == [Self.foreignPost])
        #expect(blank.namingRecipient.isEmpty)
    }

    @Test("Neither sign: no row is a candidate, so nothing is opened")
    func noSignNoCandidate() throws {
        let html = try Fixture.capture("R1203a-mp-list-foreign-storage-row-unread")
        #expect(try MPStoragePageParser.findThread(in: html, pageURL: Self.listURL, account: nil).candidates.isEmpty)
        #expect(try MPStoragePageParser.findThread(in: html, pageURL: Self.listURL, account: "user9").candidates.isEmpty)
    }

    @Test("A reply count the row does not give is not « no reply »: only the recipient's name makes that row a candidate")
    func unreadableReplyCount() throws {
        // Built in the test, never captured: the reply cell of the account's row (`R1203a` row 47) without its number.
        let captured = try Fixture.capture("R1203a-mp-list-foreign-storage-row-unread")
        let link = try #require(captured.range(of: "title=\"Sujet n°\(Self.storagePost)\""))
        let cell = try #require(captured.range(of: "<td class=\"sujetCase7\">0</td>", range: link.upperBound..<captured.endIndex))
        let html = captured.replacingCharacters(in: cell, with: "<td class=\"sujetCase7\">&nbsp;</td>")
        #expect(try MPStoragePageParser.findThread(in: html, pageURL: Self.listURL, account: "user1").candidates.isEmpty)
        #expect(try MPStoragePageParser.findThread(
            in: html, pageURL: Self.listURL, account: "user1", recipient: "user107"
        ).candidates == [Self.storagePost])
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

    static func isCandidate(_ row: PrivateMessageThread, account: String?) -> Bool {
        MPStoragePageParser.mayBeAccountThread(
            row, repliesCount: row.summary.repliesCount, account: account, recipient: "MultiMP"
        )
    }

    @Test("A row naming the recipient alone, or whose only message is the account's, is a candidate", arguments: [
        row(with: ["MultiMP"], replies: 0, last: "user1"), row(with: ["multimp"], replies: 3, last: "MultiMP"),
        row(with: ["MultiMP"], replies: 0, last: nil), row(with: ["renamed"], replies: 0, last: "User1\u{200B}"),
        row(with: ["Profil supprimé"], replies: 0, last: "user1"), row(with: [], replies: 0, last: "user1")
    ])
    func accountRows(_ row: PrivateMessageThread) {
        #expect(Self.isCandidate(row, account: "user1"))
    }

    @Test("Another member's row is not one, answered by the account or not, from a deleted member, or with the recipient in a group",
          arguments: [
              row(with: ["user2"], replies: 0, last: "user2"), row(with: ["user2"], replies: 1, last: "user1"),
              row(with: ["user2"], replies: 0, last: nil), row(with: ["user2"], replies: 0, last: ""),
              row(with: ["Profil supprimé"], replies: 0, last: "user2"),
              row(with: ["MultiMP", "user2"], replies: 0, last: "user2", group: true),
              // A group the account wrote to last: its row lists the account too (`R123a`, `R610e`).
              row(with: ["user1", "user2"], replies: 0, last: "user1", group: true),
              // Senders whose pseudo compares equal to a form of the account's key (`+` read as a space, then trimmed).
              row(with: ["C"], replies: 0, last: "C"), row(with: ["a b"], replies: 0, last: "a b")
          ])
    func foreignRows(_ row: PrivateMessageThread) {
        for account in ["user1", "C++", "a+b", "", nil] {
            #expect(!Self.isCandidate(row, account: account), "\(account ?? "nil")")
        }
    }

    @Test("Known limit: a sender the row does not name, whose old pseudo equals a form of the account's key, passes for the account")
    func unnamedSenderLimit() {
        // No capture shows it: a deleted sender still printed as last author. The thread would be opened, so marked read; its
        // first message has no edit link of the account, so it is never used as the storage.
        #expect(Self.isCandidate(Self.row(with: ["Profil supprimé"], replies: 0, last: "C"), account: "C++"))
    }

    @Test("The account is compared as `md_user` stores it, percent-encoded")
    func encodedAccountKey() {
        let row = Self.row(with: ["renamed"], replies: 0, last: "two words")
        #expect(Self.isCandidate(row, account: "two%20words"))
    }
}
