// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRClient
import HFRModels
@testable import SwiftHFR
import Testing

/// #944: the header title of each composer target, in HFR β's own wording.
@MainActor
struct ComposerTitleTests {
    private var editTarget: EditTarget? {
        EditTarget(
            link: url(
                "https://forum.hardware.fr/message.php?config=hfr.inc&cat=13&post=28563&numreponse=501&page=5&p=1&subcat=0#formulaire"
            ),
            post: 501, topic: readerTopic
        )
    }

    @Test func aReplyIsReplyingAndSoIsAQuote() {
        #expect(ComposerTitle.title(for: .reply(replyTarget)) == "Répondre")
    }

    @Test func anEditIsModifier() throws {
        #expect(ComposerTitle.title(for: .edit(try #require(editTarget))) == "Modifier")
    }

    @Test func aNewTopicIsNamed() {
        #expect(ComposerTitle.title(for: .newTopic(newTopicTarget)) == "Nouveau sujet")
    }

    @Test func aPrivateMessageToAKnownMemberNamesThem() {
        // `newMessageTarget` is the link of a message's « MP » action, `dest=user1`.
        #expect(ComposerTitle.title(for: .newPrivateMessage(newMessageTarget)) == "MP à user1")
    }

    @Test func aPrivateMessageToNobodyIsNew() throws {
        let link = url("https://forum.hardware.fr/message.php?config=hfr.inc&cat=prive&sond=&p=1&subcat=&dest=&subcatgroup=0")
        let target = try #require(NewMessageTarget(link: link))
        #expect(ComposerTitle.title(for: .newPrivateMessage(target)) == "Nouveau MP")
    }

    @Test func aBlankRecipientCountsAsNobody() {
        #expect(ComposerTitle.privateMessage(to: "  \n") == "Nouveau MP")
        #expect(ComposerTitle.privateMessage(to: " user2 ") == "MP à user2")
    }

    @Test func noTitleLosesItsAccentOrRepeatsAnother() {
        let titles = [ComposerTitle.reply, ComposerTitle.edit, ComposerTitle.newTopic, ComposerTitle.newMessage]
        #expect(Set(titles).count == titles.count)
        #expect(!titles.contains("Edition"))
    }
}

/// #944: the header reads its title from `ComposerTitle`, so the tests above are not about a type nobody calls. Put back a
/// ternary of the view's own and this fails (a hosted check of the floating row's label needs a device, #893).
struct ComposerTitleSourceTests {
    private static let composer = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appending(path: "SwiftHFR/Composer")

    private static func source(_ name: String) throws -> String {
        try String(contentsOf: composer.appending(path: name), encoding: .utf8)
    }

    @Test func theViewTakesItsTitleFromTheCatalogue() throws {
        let view = try Self.source("ReplyComposerView.swift")
        #expect(view.contains("ComposerTitle.title(for: model.target)"))
    }

    @Test func theViewWritesNoTitleOfItsOwn() throws {
        let view = try Self.source("ReplyComposerView.swift")
        for literal in ["\"Edition\"", "\"Modifier\"", "\"Nouveau sujet\"", "\"Nouveau MP\"", "\"Répondre\""] {
            #expect(!view.contains(literal), "\(literal) belongs to ComposerTitle")
        }
    }
}
