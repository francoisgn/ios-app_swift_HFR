// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
@testable import SwiftHFR
import Testing

/// #955: the merger and the block order on the prefills HFR gives for messages made of nested quotes (`R1739d`, `R1739e`:
/// `[/quotemsg]` and `[/citation]` that close nothing, several openings of one message). They are not plain lists of blocks, so
/// both take them whole and as served.
struct QuoteDraftMergerUnbalancedTests {
    static let deep = "R1739d-quote-form-nested-quotes-message"
    static let mixed = "R1739e-quote-form-quotes-in-quotes-message"

    /// The `content_form` of a quote form as the engine returns it: line breaks `\n` (these two hold no entity).
    static func prefill(_ capture: String) throws -> String {
        let page = try #require(String(data: try LiveTopicPageSourceTests.capture(capture + ".html"), encoding: .utf8))
        let match = try #require(page.firstMatch(of: /<textarea[^>]*name="content_form"[^>]*>([^<]*)<\/textarea>/))
        #expect(!match.output.1.contains("&"))
        return String(match.output.1).replacing("\r\n", with: "\n")
    }

    @Test(arguments: [deep, mixed])
    func anUnbalancedPrefillIsNotAListOfBlocks(capture: String) throws {
        let prefill = try Self.prefill(capture)
        #expect(prefill.contains("[quotemsg="))
        #expect(MultiQuoteOrder.blocks(of: prefill) == nil)
        #expect(MultiQuoteOrder.topicOrder(prefill) == prefill)
    }

    @Test(arguments: [deep, mixed])
    func itJoinsTheDraftWholeAndOnlyOnce(capture: String) throws {
        let prefill = try Self.prefill(capture)
        #expect(QuoteDraftMerger.merge(prefill, into: "") == prefill)
        let merged = QuoteDraftMerger.merge(prefill, into: "Mon brouillon")
        #expect(merged == "Mon brouillon\n\n" + prefill)
        #expect(QuoteDraftMerger.merge(prefill, into: merged) == merged)
    }

    /// A multi-quote of such a message and an earlier one keeps HFR's order, and a block the draft already holds is added again
    /// with the rest: neither can be told apart from the unbalanced tags. The second block is written here, not captured.
    @Test func inAMultiQuoteItKeepsTheServedOrderAndEveryBlock() throws {
        let other = "[quotemsg=100,1,900001]un[/quotemsg]\n\n"
        let served = try Self.prefill(Self.mixed) + "\n" + other
        #expect(MultiQuoteOrder.topicOrder(served) == served)
        #expect(QuoteDraftMerger.merge(served, into: other) == other + "\n" + served)
    }
}
