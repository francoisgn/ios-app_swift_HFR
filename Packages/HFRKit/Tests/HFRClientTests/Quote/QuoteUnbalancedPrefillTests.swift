// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import Testing
@testable import HFRClient

/// #955: the quote engine on the prefills HFR gives for messages made of nested quotes (`R1739d`, `R1739e`): the nested
/// quotes are dropped, `[/quotemsg]` and `[/citation]` close nothing, and one message has several `[quotemsg=…]` openings.
/// The engine repairs nothing: legacy posted these prefills as served too.
@Suite("Quote engine on unbalanced prefills (R1739d, R1739e, #955)")
struct QuoteUnbalancedPrefillTests {
    static let topic = TopicID(category: .forum(10), topic: 44688)
    static let deep = "R1739d"
    static let mixed = "R1739e"
    static let mixedOpening = "[quotemsg=2494690,7700,910001]"
    /// The line `R1739e` repeats in every block, `[fixed]` ones included (there its tags are the text the reader shows).
    static let line = "caca [url=https://forum.hardware.fr/]lien[/url] caca https://forum.hardware.fr/ caca"

    private func composer(_ id: String, _ session: ScriptedQuoteSession) async throws -> QuoteComposer {
        try await QuoteFlow().quote(MessageActions(quoteURL: try PostingCapture.pageURL(id)), through: session)
    }

    private func prefill(_ id: String) async throws -> String {
        try await composer(id, ScriptedQuoteSession([try PostingCapture.form(id)])).prefill
    }

    /// The `content_form` of capture `id` as served; it holds no entity.
    private func served(_ id: String) throws -> String {
        let page = try Capture.page(try #require(PostingCapture.forms[id]))
        let match = try #require(page.firstMatch(of: /<textarea[^>]*name="content_form"[^>]*>([^<]*)<\/textarea>/))
        #expect(!match.output.1.contains("&"))
        return String(match.output.1)
    }

    private func count(_ tag: String, in text: String) -> Int {
        text.components(separatedBy: tag).count - 1
    }

    // MARK: - QuoteFlow

    @Test("The prefill is HFR's, unbalanced tags included; only its line breaks become \\n", arguments: [
        (deep, 3, 10, 3), (mixed, 9, 17, 4)
    ])
    func prefillKeptAsServed(id: String, openings: Int, closings: Int, citations: Int) async throws {
        let prefill = try await prefill(id)
        #expect(prefill == (try served(id)).replacing("\r\n", with: "\n"))
        #expect(count("[quotemsg=", in: prefill) == openings)
        #expect(count("[/quotemsg]", in: prefill) == closings)
        #expect(count("[/citation]", in: prefill) == citations)
    }

    @Test("Posted as served: the body holds the same text, its line breaks CRLF", arguments: [deep, mixed])
    func postedAsServed(id: String) async throws {
        let session = ScriptedQuoteSession([try PostingCapture.form(id), try PostingCapture.answer("W14")])
        let composer = try await composer(id, session)
        _ = try await QuoteFlow().reply(composer.prefill, with: composer)
        let post = try #require(await session.requests.last)
        let body = try #require(post.body.flatMap { String(bytes: $0, encoding: .utf8) })
        let content = try #require(PostingHarness.pairs(of: body).first { $0.name == "content_form" }).value
        #expect(content == composer.prefill.replacing("\n", with: "\r\n"))
    }

    @Test("Several openings of one message are one quoted message", arguments: [(deep, 2_489_338), (mixed, 2_494_690)])
    func oneQuotedMessage(id: String, numreponse: Int) async throws {
        #expect(QuoteFlow.quotedNumbers(in: try await prefill(id)) == [numreponse])
    }

    @Test("A multi-quote with such a message: once posted, it is unselected like the others, a later selection stays")
    func multiQuoteUnselects() async throws {
        // The single quote's form stands for the multi-quote composer: same topic, same prefill shape.
        let session = ScriptedQuoteSession([try PostingCapture.form(Self.mixed), try PostingCapture.answer("W14")])
        await session.select([2_494_690], in: Self.topic)
        let token = QuoteSelectionToken(forum: "hardwarefr", topic: Self.topic, numreponse: 2_494_690)
        let composer = try await QuoteFlow().multiQuote(
            token, answerFormURL: try PostingCapture.pageURL(Self.mixed), through: session
        )
        await session.select([2_489_338], in: Self.topic)
        _ = try await QuoteFlow().reply(composer.prefill, with: composer)
        #expect(await session.selection(of: Self.topic) == "|2489338")
    }

    // MARK: - QuoteSelectionFormatter

    @Test("R1739d holds no text: whatever is selected, the prefill is unchanged", arguments: [
        "caca", "table", "citation", "quotemsg", "7691"
    ])
    func nothingToSelect(selection: String) async throws {
        let prefill = try await prefill(Self.deep)
        #expect(QuoteSelectionFormatter.format(prefill, selection: selection, bold: false) == prefill)
        #expect(QuoteSelectionFormatter.format(prefill, selection: selection, bold: true) == prefill)
    }

    @Test("R1739e: an excerpt is one balanced block, the unbalanced rest is dropped", arguments: [
        "lien", "container container", "container container table / spolier"
    ])
    func excerptIsBalanced(selection: String) async throws {
        let excerpt = QuoteSelectionFormatter.format(try await prefill(Self.mixed), selection: selection, bold: false)
        #expect(excerpt == Self.mixedOpening + selection + "[/quotemsg]\n")
    }

    @Test("R1739e: a selection the prefill does not hold changes nothing")
    func absentSelection() async throws {
        let prefill = try await prefill(Self.mixed)
        #expect(QuoteSelectionFormatter.format(prefill, selection: "absent", bold: false) == prefill)
        #expect(QuoteSelectionFormatter.format(prefill, selection: "absent", bold: true) == prefill)
    }

    @Test("R1739e: a line of a [fixed] block that shows brackets gives one block, as legacy did (#1242)")
    func bracketsInRawBlock() async throws {
        let prefill = try await prefill(Self.mixed)
        #expect(prefill.contains("[fixed]\n\(Self.line)\n[/fixed]"))
        let excerpt = QuoteSelectionFormatter.format(prefill, selection: Self.line, bold: false)
        #expect(excerpt == Self.mixedOpening + Self.line + "[/quotemsg]\n")
    }

    @Test("R1739e: « gras » leaves that line alone, a [b] inside [fixed] would be shown as text (#1242)")
    func bracketsInRawBlockNotBolded() async throws {
        let prefill = try await prefill(Self.mixed)
        #expect(QuoteSelectionFormatter.format(prefill, selection: Self.line, bold: true) == prefill)
    }

    @Test("R1739e: bolding keeps the first block that holds the selection, up to its first [/quotemsg]")
    func boldKeepsOneBlock() async throws {
        let prefill = try await prefill(Self.mixed)
        let bold = QuoteSelectionFormatter.format(prefill, selection: "container container", bold: true)
        let quoted = "[quote]\n\(Self.line)\n"
        // The third block: HFR dropped one `[/quote]` of the two, and the engine does not add it back.
        #expect(bold == Self.mixedOpening + "\n\n\n[b]container container[/b]\n-------------------\n"
            + quoted + "\n" + quoted + "[/quote]\n[/quotemsg]\n")
        #expect(count("[quote]", in: bold) == 2 && count("[/quote]", in: bold) == 1)
    }
}
