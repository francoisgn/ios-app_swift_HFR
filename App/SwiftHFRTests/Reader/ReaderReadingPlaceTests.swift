// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRParsing
@testable import SwiftHFR
import Testing

/// LOT-145: what a reader says it shows, for a relaunch to come back to.
@MainActor
struct ReaderReadingPlaceTests {
    private func reader(_ topic: TopicID = readerTopic, page: Int = 2, anchor: Int? = nil) -> TopicReaderModel {
        TopicReaderModel(
            target: ReaderTarget(source: .topic(topic), page: page, anchor: anchor), title: "Sujet",
            source: FakeTopicPages { target in
                var page = readerPage(page: target.page)
                if case .topic(let asked) = target.source { page.topicID = asked }
                return page
            }
        )
    }

    /// Signed out too: no store records a visitor's positions (`positions` is nil), the window still knows the message.
    @Test func theMessageReportedIsThePlaceEvenForAVisitor() async throws {
        let reader = reader()
        #expect(reader.readingPlace == nil)
        await reader.onAppear()
        #expect(reader.positions == nil)
        #expect(reader.readingPlace == ReadingPlace(topic: readerTopic, page: 2, message: nil))
        await reader.recordPosition(post: 201, token: try #require(reader.document?.token))
        #expect(reader.readingPlace == ReadingPlace(topic: readerTopic, page: 2, message: 201))
        // Another page: the message of the page before is not its own.
        await reader.goToPage(3)
        #expect(reader.readingPlace == ReadingPlace(topic: readerTopic, page: 3, message: nil))
    }

    @Test func untilAReportThePlaceIsWhereThePageOpened() async {
        let reader = reader(anchor: 201)
        await reader.onAppear()
        #expect(reader.readingPlace?.message == 201)
    }

    @Test func theReaderALinkPushedIsThePlaceAndGoingBackReturnsToTheFirst() async throws {
        let first = reader()
        await first.onAppear()
        let other = TopicID(category: .forum(13), topic: 9)
        first.follow(ReaderTarget(source: .topic(other), page: 4))
        // Not loaded yet: still the page under it.
        #expect(first.topReadingPlace?.topic == readerTopic)
        await first.linkedReader?.onAppear()
        #expect(first.topReadingPlace == ReadingPlace(topic: other, page: 4, message: nil))
        first.closeLinkedReader()
        #expect(first.topReadingPlace?.topic == readerTopic)
    }

    @Test func aPrivateConversationIsNoPlaceNorIsWhatIsUnderIt() async {
        let conversation = TopicID(category: .privateMessages, topic: 12)
        let alone = reader(conversation)
        await alone.onAppear()
        #expect(alone.topReadingPlace == nil)
        let topic = reader()
        await topic.onAppear()
        topic.follow(ReaderTarget(source: .topic(conversation)))
        #expect(topic.topReadingPlace == nil)
    }

    /// The posts quoting a message (#1039) are no page of the topic: the page they were opened from is the place.
    @Test func theQuoteViewLeavesThePlaceToThePageUnderIt() async {
        let first = reader()
        await first.onAppear()
        first.follow(ReaderTarget(source: .quotingMessages(HFRQuotingLink(topic: readerTopic, subcategory: nil, numreponse: 201))))
        await first.linkedReader?.onAppear()
        #expect(first.linkedReader?.page != nil)
        #expect(first.topReadingPlace == ReadingPlace(topic: readerTopic, page: 2, message: nil))
    }

    /// Opened at a message, not at a flag: the page lands there without the « Nouveau » line, also after « Réessayer ».
    @Test func openingAtAMessageDrawsNoSeparator() async throws {
        let pages = FakeTopicPages()
        let atMessage = TopicReaderModel(
            target: ReaderTarget(source: .topic(readerTopic), page: 2), source: pages, opensAtMessage: 201
        )
        let plain = TopicReaderModel(target: ReaderTarget(source: .topic(readerTopic), page: 2), source: pages)
        await atMessage.onAppear()
        await plain.onAppear()
        #expect(atMessage.document?.anchor == 201)
        #expect(plain.document?.anchor == nil)
        #expect(try #require(atMessage.document?.html) == plain.document?.html)
        let failing = FakeTopicPages { (_) async throws(ListLoadError) -> ReaderPage in throw .offline }
        let retried = TopicReaderModel(
            target: ReaderTarget(source: .topic(readerTopic), page: 2), source: failing, opensAtMessage: 201
        )
        await retried.onAppear()
        failing.handler = { target in readerPage(page: target.page) }
        await retried.retry()
        #expect(retried.document?.anchor == 201)
    }
}
