// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import SwiftSoup
import Testing
@testable import HFRParsing

/// #317: SwiftSoup's own bytes of a crossed `<span class="u"><strong>x</span></strong>` lose the `</strong>`, and the second parse
/// put what follows in bold, one `<strong>` deeper per pair. The page's own tree is the reference: it is the one a browser
/// builds (compared with headless Chrome in the PR: the 1,250 messages of the corpus and 20,010 crossed sources).
@Suite("Whole-tree HTML of a message")
struct WholeTreeHTMLTests {
    /// The content element of `html`, a message as the thread page holds it, with the document that keeps it alive.
    private static func parsed(_ html: String) throws -> (document: Document, content: Element) {
        let document = try HTMLDocumentLoader.document(from: "<html><body><table><tr><td><div id=\"para0\">" + html
            + "<div style=\"clear: both;\"> </div></div></td></tr></table></body></html>")
        document.outputSettings().prettyPrint(pretty: false)
        return (document, try #require(try document.getElementById("para0")))
    }

    /// The deepest nesting of `tag` in `html`.
    private static func depth(of tag: String, in html: String) -> Int {
        var depth = 0, deepest = 0
        for piece in html.split(separator: "<") {
            if piece.hasPrefix("\(tag)>") { depth += 1 } else if piece.hasPrefix("/\(tag)>") { depth -= 1 }
            deepest = max(deepest, depth)
        }
        return deepest
    }

    // MARK: - What the member sees

    /// The expected HTML is what Chrome builds from the same string.
    @Test("The text after a crossed pair keeps its own style", arguments: [
        ("<p><span class=\"u\"><strong>x</span></strong> y", "<p><span class=\"u\"><strong>x</strong></span> y</p>"),
        ("<p><strong><em>x</strong></em> y", "<p><strong><em>x</em></strong> y</p>"),
        ("<p><span style=\"color:#ff0000\"><strong>x</span></strong> y",
         "<p><span style=\"color:#ff0000\"><strong>x</strong></span> y</p>"),
        ("<p><span class=\"u\"><strong>x</span> y</strong> z", "<p><span class=\"u\"><strong>x</strong></span><strong> y</strong> z</p>"),
        ("<p><span class=\"u\"><strong>x</span></strong> y</p>", "<p><span class=\"u\"><strong>x</strong></span> y</p>"),
        ("<p><table class=\"quote\"><tr><td><p><span class=\"u\"><strong>x</span></strong> y</p></td></tr></table><p>z",
         "<table class=\"quote\"><tbody><tr><td><p><span class=\"u\"><strong>x</strong></span> y</p></td></tr></tbody></table><p>z</p>")
    ])
    func crossedPairs(served: String, shown: String) throws {
        let page = try Self.parsed(served)
        let html = try #require(WholeTreeHTML.inner(of: page.content))
        #expect(try MessageContentNormalizer.normalize(contentHTML: html).html == shown)
    }

    // MARK: - The corpus

    /// The messages whose output #317 changed: one message, in the five captures that serve it. SwiftSoup 2.15.1 keeps its
    /// `</strong>`, which empties this list, but not those of `randomCrossedTags`: `WholeTreeHTML` stays needed there.
    private static let changed = [
        "P03m-topic-p1-logged-in-favourite 2666649", "R122d-topic-search-word-no-filter 2666649", "R20-topic-p1-anon 2666649",
        "R21-topic-p1-logged-in 2666649", "R267a-topic-signature-separator-anon 2666649"
    ]

    @Test("On every captured message: the page's own tree; only the message with crossed tags changed, and only its formatting")
    func corpus() throws {
        let folder = try #require(Bundle.module.resourceURL).appending(path: "Fixtures/captures")
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "html" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        var changed: [String] = [], messages = 0
        for file in files {
            let html = Fixture.decoded(try Data(contentsOf: file))
            guard html.contains("id=\"para") else { continue }
            let document = try HTMLDocumentLoader.document(from: html)
            for extracted in try MessageBlockParser.extract(from: document) {
                messages += 1
                let label = "\(file.deletingPathExtension().lastPathComponent) \(extracted.block.numreponse)"
                let content = try MessageContentNormalizer.normalize(contentHTML: extracted.block.contentHTML)
                #expect(content == (try MessageContentNormalizer.normalize(extracted.content, relativeTo: HFRURL.base)), "\(label)")
                // What was served before: SwiftSoup's bytes as they are.
                let copied = try extracted.content.html()
                guard copied != extracted.block.contentHTML else { continue }
                changed.append(label)
                let before = try MessageContentNormalizer.normalize(contentHTML: copied)
                #expect(content.html != before.html, "\(label)")
                #expect(try Self.text(content.html) == Self.text(before.html), "\(label): text")
                var formattingOnly = before
                formattingOnly.html = content.html
                #expect(content == formattingOnly, "\(label): signature, images, smileys, links, embeds or quotes")
            }
        }
        #expect(changed == Self.changed && messages >= 1_250, "\(changed) \(messages)")
    }

    private static func text(_ html: String) throws -> String {
        try HTMLDocumentLoader.body(ofFragment: html).text().filter { !$0.isWhitespace }
    }

    // MARK: - Crossed BBCode

    /// Two thousand sources of random tags, most of them crossed or unclosed; the seed is fixed.
    @Test("On random crossed BBCode, the preview is the tree of HFR's own string")
    func randomCrossedTags() throws {
        let pieces = [
            "[b]", "[/b]", "[i]", "[/i]", "[u]", "[/u]", "[strike]", "[/strike]", "[b]", "[/b]", "[i]", "[/i]", "[u]", "[/u]",
            "[quote]", "[/quote]", "[quotemsg=5,1,2]", "[/quotemsg]", "[spoiler]", "[/spoiler]", "[code]", "[/code]", "[fixed]",
            "[/fixed]", "[url]https://youtu.be/abc[/url]", "[url=https://youtu.be/def]", "[/url]", "[*]", "[#ff0000]", "[/#ff0000]",
            "[img]https://i.example/a.png[/img]", "\r\n", "\r\n\r\n"
        ]
        var random = Xorshift(state: 317)
        let writer = HFRBBCodeWriter(smileysEnabled: false, smileys: [:])
        var lost = 0
        for _ in 0..<2_000 {
            var source = ""
            for word in 0..<Int.random(in: 3...18, using: &random) {
                source += pieces.randomElement(using: &random) ?? ""
                if Bool.random(using: &random) { source += "w\(word) " }
            }
            let page = try Self.parsed(writer.html(for: source))
            let expected = try MessageContentNormalizer.normalize(page.content, relativeTo: HFRURL.base)
            #expect(try BBCodeRenderer.render(source, options: BBCodeRenderOptions(smileysEnabled: false)) == expected, "\(source)")
            if try MessageContentNormalizer.normalize(contentHTML: page.content.html()) != expected { lost += 1 }
        }
        // The sources hold the shape: SwiftSoup's bytes alone give another message.
        #expect(lost > 20, "\(lost)")
    }

    private struct Xorshift: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return state
        }
    }

    // MARK: - Bounded work

    /// Counts the work, not the time, so a loaded runner changes nothing: the time was the depth, one open `<strong>` more per
    /// pair for the tree builder to search at each tag. 128 KB of source.
    @Test("Thousands of crossed pairs nest no deeper than one")
    func crossedPairsDoNotNest() throws {
        let pairs = 7_710
        let writer = HFRBBCodeWriter(smileysEnabled: false, smileys: [:])
        let page = try Self.parsed(writer.html(for: String(repeating: "[u][b]x[/u][/b]\r\n", count: pairs)))
        let html = try #require(WholeTreeHTML.inner(of: page.content))
        // Checked before the second parse, which is the slow one on a string that nests.
        try #require(WholeTreeHTML.tagsNest(in: html) && Self.depth(of: "strong", in: html) == 1)
        let content = try MessageContentNormalizer.normalize(contentHTML: html)
        #expect(Self.depth(of: "strong", in: content.html) == 1)
        #expect(content.html.matches(of: /<strong>/).count == pairs)
    }

    /// Ten thousand open elements, on the stack of a background thread of iOS and macOS whatever the platform: Linux gives its
    /// own threads a larger one.
    @Test("The stack does not grow with the nesting", arguments: [
        ("<em>x</span></em> y", 0), ("<em>x</em> y", 0), ("<em>x</em> y", 10_000)
    ])
    func deepNesting(inside: String, closed: Int) async throws {
        let served = String(repeating: "<span>", count: 10_000) + inside + String(repeating: "</span>", count: closed)
        let (expected, content) = try await Self.onSmallStack {
            let page = try Self.parsed(served)
            let html = try #require(WholeTreeHTML.inner(of: page.content))
            return (try MessageContentNormalizer.normalize(page.content, relativeTo: HFRURL.base),
                    try MessageContentNormalizer.normalize(contentHTML: html))
        }
        // Compared apart: a failure would print both strings.
        let isSameTree = content == expected
        #expect(isSameTree && Self.depth(of: "span", in: content.html) == 10_000)
    }

    /// Runs `body` on a thread of its own with a stack of 512 KB.
    private static func onSmallStack<Value: Sendable>(_ body: @escaping @Sendable () throws -> Value) async throws -> Value {
        try await withCheckedThrowingContinuation { continuation in
            let thread = Thread { continuation.resume(with: Result { try body() }) }
            thread.stackSize = 512 * 1_024
            thread.start()
        }
    }

    // MARK: - The check

    @Test("Tags nest: optional end tags, void elements, quoted `>` and text are read as HTML does", arguments: [
        ("", true), ("a < b > c", true), ("<p>a<p>b", true), ("<ul><li>a<li>b</ul>", true), ("a<br>b<br /><img src=\"x\">", true),
        ("<a title=\"</a>\" href='>'>x</a>", true), ("<!-- c --><strong>x</strong>", true), ("<STRONG>x</strong>", true),
        ("<strong>x", false), ("x</strong>", false), ("<span><strong>x</span></strong>", false), ("<span><strong>x</span>", false),
        ("<strong", false), ("<", true), ("</", true)
    ])
    func tagsNest(html: String, nests: Bool) {
        #expect(WholeTreeHTML.tagsNest(in: html) == nests)
    }
}
