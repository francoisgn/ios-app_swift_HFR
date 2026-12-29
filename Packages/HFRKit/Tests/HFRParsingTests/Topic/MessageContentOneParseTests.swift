// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import Testing
@testable import HFRParsing

/// #803: a message is parsed once. Its embeds and quotes are read on the normalizer's output tree, and must be the ones a
/// second parse of `MessageContent.html` gives, which is how they were read before.
@Suite("Message content — one parse per message")
struct MessageContentOneParseTests {
    /// Every capture that holds a message, not only the oracles' pages.
    private static func captures() throws -> [(name: String, blocks: [MessageBlock])] {
        let folder = try #require(Bundle.module.resourceURL).appending(path: "Fixtures/captures")
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "html" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        return try files.compactMap { file in
            let html = Fixture.decoded(try Data(contentsOf: file))
            // Every message block is anchored on its `div#para<numreponse>`.
            guard html.contains("id=\"para") else { return nil }
            let blocks = try MessageBlockParser.blocks(in: html)
            return blocks.isEmpty ? nil : (file.lastPathComponent, blocks)
        }
    }

    private static func expectSameAsSecondParse(_ content: MessageContent, _ label: String) throws {
        #expect(content.embeds == (try MessageEmbedDetector.embeds(inNormalizedHTML: content.html)), "\(label): embeds")
        #expect(content.quotes == (try MessageQuoteAnalyzer.quotes(inContentHTML: content.html)), "\(label): quotes")
    }

    @Test("Embeds and quotes equal those of a second parse, on every message of every capture")
    func sameAsSecondParseOnTheCorpus() throws {
        var pages = 0, embeds = 0, quotes = 0, nested = 0
        for (name, blocks) in try Self.captures() {
            pages += 1
            for block in blocks {
                let content = try MessageContentNormalizer.normalize(contentHTML: block.contentHTML)
                try Self.expectSameAsSecondParse(content, "\(name) \(block.numreponse)")
                embeds += content.embeds.count
                quotes += content.quotes.count
                nested += content.quotes.filter { $0.depth > 1 }.count
            }
        }
        // The comparison has something to compare: at least what the oracle pages alone hold.
        #expect(pages >= 20 && embeds >= 133 && quotes >= 246 && nested >= 3, "\(pages) \(embeds) \(quotes) \(nested)")
    }

    @Test("They also do on sources whose tags cross, through the preview's repair of a posted message", arguments: [
        "[b][quote]x[/b][/quote]",
        "[quotemsg=5,1,2]a[quote]b[/quote][b]c[/quotemsg]d[/b]",
        "[i][spoiler][quote]x[/i][url]https://youtu.be/abc[/url][/quote][/spoiler]",
        "[url]https://youtu.be/abc[/url]\r\n[b]https://youtu.be/def[u][/b]https://vimeo.com/12[/u]",
        "[quote][fixed]a[/quote]b[/fixed][quote]c[/quote]",
        "[url=https://youtu.be/abc][quote]x[/quote][/url][quote]y[/quote]"
    ])
    func sameAsSecondParseOnCrossedTags(source: String) throws {
        try Self.expectSameAsSecondParse(try BBCodeRenderer.render(source), source)
    }

    /// A thousand sources of random tags, opened, closed and crossed; the seed is fixed, so every run reads the same ones.
    @Test("They also do on random BBCode, crossed and unclosed tags included")
    func sameAsSecondParseOnRandomSources() throws {
        let pieces = [
            "[b]", "[/b]", "[i]", "[/i]", "[u]", "[/u]", "[quote]", "[/quote]", "[quotemsg=5,1,2]", "[/quotemsg]", "[spoiler]",
            "[/spoiler]", "[code]", "[/code]", "[fixed]", "[/fixed]", "[url]https://youtu.be/abc[/url]", "[url=https://youtu.be/def]",
            "[/url]", "[img]https://i.example/a.png[/img]", "\r\n", "\r\n\r\n", "x ", "[#ff0000]", "[/#ff0000]", "[*]"
        ]
        var random = SeededGenerator(state: 803)
        var embeds = 0, quotes = 0
        for _ in 0..<1_000 {
            let source = (0..<Int.random(in: 2...14, using: &random)).compactMap { _ in pieces.randomElement(using: &random) }.joined()
            let content = try BBCodeRenderer.render(source)
            try Self.expectSameAsSecondParse(content, source)
            embeds += content.embeds.count
            quotes += content.quotes.count
        }
        #expect(embeds > 0 && quotes > 0)
    }

    /// Xorshift: enough to vary the sources, the same on every platform.
    private struct SeededGenerator: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return state
        }
    }

    /// The largest captures: 40 messages each, with links and quotes. Counts the parses, not the time (#1733, #1215).
    @Test("Normalizing a message parses it once, its embeds and quotes included", arguments: [
        "R21-topic-p1-logged-in", "R298b-topic-id-form-1711-logged-in"
    ])
    func oneParsePerMessage(name: String) throws {
        let blocks = try MessageBlockParser.blocks(in: try Fixture.capture(name))
        let counter = HTMLDocumentLoader.ParseCounter()
        let contents = try HTMLDocumentLoader.$parseCounter.withValue(counter) {
            try blocks.map { try MessageContentNormalizer.normalize(contentHTML: $0.contentHTML) }
        }
        #expect(counter.count == blocks.count, "\(name): \(counter.count) parses for \(blocks.count) messages")
        #expect(contents.contains { $0.html.contains("cLink") } && contents.contains { !$0.quotes.isEmpty }, "\(name)")
    }

    @Test("A quote in the signature is not one of the content's")
    func signatureQuotesAreLeftOut() throws {
        let table = "<table class=\"quote\"><tr><td><p>x</p></td></tr></table>"
        let content = try MessageContentNormalizer.normalize(contentHTML: "\(table)<span class=\"signature\">\(table)</span>")
        #expect(content.quotes == [MessageQuote(depth: 1)])
    }

    @Test("Deeply nested quotes and links are read on a background thread's stack")
    func deepNesting() async throws {
        let depth = 1_000
        let html = String(repeating: "<table class=\"quote\"><tr><td>", count: depth)
            + "<a class=\"cLink\" href=\"https://youtu.be/abc\">x</a>"
        let content = try await Task.detached { try MessageContentNormalizer.normalize(contentHTML: html) }.value
        #expect(content.quotes.map(\.depth) == Array(1...depth))
        #expect(content.embeds.isEmpty)
    }
}
