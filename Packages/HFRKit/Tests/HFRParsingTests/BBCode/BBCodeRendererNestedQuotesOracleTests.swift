// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import Testing
@testable import HFRParsing

/// ADR 0014 §2 against `R955a` (#955, `POST /apercu.php`, nothing posted): `[quote]`, `[quotemsg=…]` and `[citation][nom]…`
/// in turn, six levels deep, with `[fixed]`, `[cpp]`, `[code=javascript]` and `[spoiler]` in each level.
///
/// The renderer writes three of these tags as text (LOT-097 "Known gaps"). HFR's block for each is replaced by its source,
/// counted (LESSONS 51); everything else, the nesting and every line break included, is compared as HFR wrote it.
@Suite("BBCode renderer against HFR's preview of deep, mixed-kind quotes (R955a, #955)")
struct BBCodeRendererNestedQuotesOracleTests {
    typealias Batch2 = BBCodeRendererBatch2OracleTests
    typealias Oracle = BBCodeRendererOracleTests

    static let capture = "R955a-apercu-mixed-quotes-6-deep"

    /// The end of a quote block in HFR's bytes, and the paragraph opened after it.
    static let quoteEnd = "<hr size=\"1\" /></td></tr></table></div><p>"

    /// `html` with each `block` replaced by `source`, which must happen `count` times.
    static func replacing(_ block: String, with source: String, count: Int, in html: String) -> String {
        #expect(html.components(separatedBy: block).count - 1 == count, "\(source)")
        return html.replacing(block, with: source)
    }

    /// HFR's preview with the tags the renderer does not know given back as typed: 2 `[quotemsg]`, 2 `[citation]`, 6 `[code=…]`.
    static func previewWithUnknownTagsAsText() throws -> String {
        var html = try Oracle.previewBody(capture)
        // `[quotemsg=1,1,<id>]`: a header link HFR writes from the id (levels 2 and 5).
        let link = try #require(html.firstMatch(of: /<b class="s1"><a href="[^"]*#t1" class="Topic">user1 a écrit :<\/a><\/b>/)).output
        let container = "</p><div class=\"container\"><table class=\"oldcitation\"><tr class=\"none\"><td>"
        html = replacing(container + link + "<hr size=\"1\" /><p>", with: "[quotemsg=1,1,900001]", count: 2, in: html)
        // `[citation][nom]X[/nom]`: a header without a link, its content outside a `<p>` (levels 3 and 6).
        html = replacing(
            container + "<b class=\"s1\">user3 a écrit </b> :<hr size=\"1\" />", with: "[citation][nom]user3[/nom]", count: 2, in: html
        )
        for level in [2, 5] {
            html = replacing("after \(level)<br /></p>" + quoteEnd, with: "after \(level)[/quotemsg]", count: 1, in: html)
        }
        for level in [3, 6] {
            html = replacing("after \(level)<br />" + quoteEnd, with: "after \(level)[/citation]", count: 1, in: html)
        }
        // `[code=javascript]`: a `pre` with the colours of another highlighter than `[code]`'s.
        let code = /<\/p><table ondblclick="[^"]*" class="code">.*?<span class="kw2">var<\/span> level([1-6]) = .*?<\/table><p>/
        #expect(html.matches(of: code).map { String($0.output.1) } == ["1", "2", "3", "4", "5", "6"])
        return html.replacing(code) { "[code=javascript]var level\($0.output.1) = \($0.output.1);[/code]" }
    }

    @Test("Equal to HFR but for the tags the renderer writes as text: 2 [quotemsg], 2 [citation], 6 [code=…]")
    func mixedQuotesSixDeep() throws {
        let mapped = try Oracle.oracle(contentHTML: Self.previewWithUnknownTagsAsText())
        var expected = mapped
        // The two `[quote]` (levels 1 and 4): the known `oldquote` shape.
        expected.html = Batch2.quoteShapeMapped(mapped.html, quotes: 2)
        let actual = try Batch2.render(Batch2.source("R955a"))
        Oracle.expectEqual(actual, expected)
        // Not vacuous: one block of each rendered kind per level, in both.
        for table in ["fixed", "code", "spoiler"] {
            #expect(expected.html.components(separatedBy: "<table class=\"\(table)\">").count - 1 == 6, "\(table)")
        }
        #expect(expected.html.contains("innermost text"))
    }

    @Test("What HFR renders there: six quotes, each inside the one before, and no tag left as text")
    func previewShape() throws {
        let html = try Oracle.previewBody(Self.capture)
        for (kind, count) in ["oldquote": 2, "oldcitation": 4, "fixed": 6, "code": 12, "spoiler": 6] {
            #expect(BBCodeNestingCaptureTests.tableCount(kind, in: html) == count, "\(kind)")
        }
        // `maxQuoteDepth` does not know the `oldquote` class: read it as `quote`.
        let named = html.replacing("class=\"oldquote\"", with: "class=\"quote\"")
        #expect(BBCodeNestingCaptureTests.maxQuoteDepth(in: named) == 6)
        // `a[1]` … `a[6]` are the text of the `[fixed]` blocks; no other bracket is left.
        let body = try Oracle.oracle(contentHTML: html).html
        #expect(body.matches(of: /\[[^\]]*\]/).map { String($0.output) } == (1...6).map { "[\($0)]" })
    }
}
