// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
@testable import HFRParsing
@testable import SwiftHFR
import Testing

/// #1498: the page's HTML document is string work only. The video cards are read once, where the page is parsed (off the
/// main actor), and stored on the message like its quotes; the builder never parses.
struct ReaderVideoCardsOffMainTests {
    private static let address = "https://youtu.be/dQw4w9WgXcQ?t=5"
    private static let content = """
        <table class="citation"><tbody><tr class="cBackHeader fixed"><td><b class="s1">\
        <a href="/hfr/Discussions/Cuisine/pizza-maison-sujet_28563_1.htm#t5" class="Topic">Auteur a écrit :</a></b></td></tr>\
        <tr class="cBackCouleurTab1"><td><p>cité</p></td></tr></tbody></table>\
        <p><b><a class="cLink" href="\(address)">\(address)</a></b></p>
        """

    /// Marks every block with the same content, so the test controls what the parser's output holds.
    private struct FixedNormalizer: MessageContentNormalizing {
        func normalize(contentHTML: String, pageURL: URL) throws(ParsingError) -> MessageContent {
            MessageContent(html: ReaderVideoCardsOffMainTests.content)
        }
    }

    @Test func aParsedMessageHoldsItsCard() throws {
        let html = try #require(String(bytes: try LiveTopicPageSourceTests.capture("R20-topic-p1-anon.html"), encoding: .utf8))
        let page = try LiveTopicPageSource.parse(
            html, pageURL: url("https://forum.hardware.fr/hfr/Discussions/Cuisine/pizza-maison-sujet_28563_1.htm"),
            normalizer: FixedNormalizer()
        )
        #expect(!page.messages.isEmpty)
        for message in page.messages {
            #expect(message.videoCards.map(\.postedAddress) == [Self.address])
        }
    }

    @Test func aMessageWithoutALinkHoldsNoCard() {
        #expect(ReaderMessage.videoCards(of: MessageContent(html: "<p>Bonjour</p>")).isEmpty)
    }

    @Test func theBuilderDoesNotCallAnyDetector() throws {
        let source = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "SwiftHFR/Reader/TopicHTMLBuilder.swift")
        let text = try String(contentsOf: source, encoding: .utf8)
        #expect(!text.contains("YouTubeLinkDetector") && !text.contains("MessageEmbedDetector") && !text.contains("SwiftSoup"))
    }

    /// Before the change each message with a YouTube link added one parse to the build. Counts the parses, not the time
    /// (#1215): two wall-clock times compared failed on a loaded runner.
    @Test func cardsAddOnlyStringWorkToTheDocument() {
        // The counter sees the parses the app makes: reading the cards of one message is one, so the zero below means none.
        let (card, reading) = parses { ReaderMessage.videoCards(of: MessageContent(html: Self.content)) }
        #expect(reading == 1)
        #expect(card.count == 1)
        var page = readerPage(page: 1)
        let template = page.messages[0]
        page.messages = (0..<40).map { index in
            var message = template
            message.numreponse = 100 + index
            message.content = MessageContent(html: Self.content)
            message.quotes = [MessageQuote(author: "Auteur", citedNumreponse: 5)]
            message.videoCards = card
            return message
        }
        let (document, building) = parses {
            TopicHTMLBuilder.document(for: page, token: 1, options: ReaderRenderOptions(embedsVideos: true))
        }
        #expect(building == 0, "the build parsed \(building) times")
        // The build did write the cards, one per message.
        #expect(document.components(separatedBy: "class=\"video-card\"").count == page.messages.count + 1)
    }

    /// What `work` gives, and the parses of a page or a fragment it made on this task.
    private func parses<T>(_ work: () -> T) -> (T, Int) {
        let counter = HTMLDocumentLoader.ParseCounter()
        let result = HTMLDocumentLoader.$parseCounter.withValue(counter) { work() }
        return (result, counter.count)
    }
}
