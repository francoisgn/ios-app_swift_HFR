// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRModels
import HFRStorage

extension TopicReaderModel {
    /// Takes what writes on the account's behalf: the position recorder (LOT-111) and the composer's placement of the legacy
    /// drafts (LOT-158), nil when the reader offers no reply.
    func adopt(_ services: ReaderServices, composer: ComposerServices?) {
        positions = services.positions
        legacyDrafts = composer?.legacyDrafts
    }

    /// The web view reports `post` as the topmost message of document `token`: recorded as the reading position, for an account, and
    /// kept as the place a relaunch comes back to (`readingPlace`, LOT-145). A report
    /// of an older document, of a message the page on screen does not hold, or of a continuation block is ignored.
    func recordPosition(post: Int, token: Int) async {
        // The quote view (#1039) lists posts from anywhere in the topic, under the page number 1: none is where the user reads.
        if case .quotingMessages = (shown ?? requested).source { return }
        guard token == document?.token, let page, let topic = page.topicID, page.holds(post) else { return }
        if readingPost != post { readingPost = post }
        await positions?.record(ReadingPosition(page: page.currentPage, messageNumber: post), in: topic)
    }

    /// What this reader shows, for a relaunch to come back to (LOT-145): topic, page, and the message at the top of the screen, or
    /// the one the page opened at until the web view reports one. Nil while no message is shown, and for the quote view (#1039),
    /// which is no page of its topic.
    var readingPlace: ReadingPlace? {
        if case .quotingMessages = requested.source { return nil }
        guard let page, !page.messages.isEmpty, let topic = page.topicID else { return nil }
        let message = readingPost.flatMap { page.holds($0) ? $0 : nil } ?? document?.anchor
        return ReadingPlace(topic: topic, page: page.currentPage, message: message)
    }

    /// No view shows this reader, and it is not a full-screen composer of its own that covers it: the member went back (LOT-145).
    var hasLeftScreen: Bool { !isOnScreen && openComposers.isEmpty }

    /// The place shown on top of this reader's stack: its own, or that of the last reader its links pushed that shows one. Nil as
    /// soon as a private conversation is on top: what a scene keeps names no conversation.
    var topReadingPlace: ReadingPlace? {
        var place: ReadingPlace?
        var reader: TopicReaderModel? = self
        while let current = reader {
            place = current.isPrivateConversation ? nil : current.readingPlace ?? place
            reader = current.linkedReader
        }
        return place
    }
}

/// A topic, one of its pages, and the message at the top of the screen (nil: the page's top).
struct ReadingPlace: Equatable, Sendable {
    let topic: TopicID
    let page: Int
    let message: Int?
}

private extension ReaderPage {
    /// Whether the page shows message `post` as its own, not as the copy of the previous page's last one.
    func holds(_ post: Int) -> Bool { messages.contains { !$0.isContinuation && $0.numreponse == post } }
}
