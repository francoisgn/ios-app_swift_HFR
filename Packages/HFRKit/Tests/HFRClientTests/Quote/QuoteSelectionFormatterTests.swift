// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors and the legacy authors in CREDITS.md

import Foundation
import Testing
@testable import HFRClient

/// The selection formatter: legacy's cases (`HFRswiftTests/ReplyPostingServiceTests.swift:1101-1132` at `2440d79`), then
/// what legacy left unsaid, on small prefills and on the captured multi-quote prefill of `R47c`.
@Suite("Quote selection formatter")
struct QuoteSelectionFormatterTests {
    private static let single = "[quotemsg=1,2,3]Bonjour tout le monde[/quotemsg]\n"
    /// `R47c`'s prefill as HFR serves it, line breaks read as `\n` (LOT-036): two blocks, each followed by two LF.
    private static let captured = "[quotemsg=1980875029,1,900002]fixture-test 1, line 1 (CRLF)\nline 2[/quotemsg]\n\n"
        + "[quotemsg=1980875030,2,900002]fixture-test 2, edited (W15)[/quotemsg]\n\n"

    private func format(_ prefill: String, _ selection: String, bold: Bool) -> String {
        QuoteSelectionFormatter.format(prefill, selection: selection, bold: bold)
    }

    // MARK: - Legacy cases

    @Test("One block: the selection replaces its text")
    func keepsOnlySelection() {
        #expect(format(Self.single, "tout le monde", bold: false) == "[quotemsg=1,2,3]tout le monde[/quotemsg]\n")
    }

    @Test("One block: the selection is bolded in the whole quote")
    func boldsSelection() {
        #expect(format(Self.single, "tout le monde", bold: true) == "[quotemsg=1,2,3]Bonjour [b]tout le monde[/b][/quotemsg]\n")
    }

    @Test("Several blocks: the block holding the selection is kept alone")
    func usesMatchingBlock() {
        let prefill = "[quotemsg=1,2,3]Premier message[/quotemsg]\n[quotemsg=4,5,6]Deuxieme message cible[/quotemsg]"
        #expect(format(prefill, "message cible", bold: false) == "[quotemsg=4,5,6]message cible[/quotemsg]\n")
    }

    // MARK: - Beyond legacy's tests

    @Test("The multi-quote prefill used here is R47c's, as the flow returns it")
    func capturedPrefill() throws {
        #expect(Self.captured == (try QuoteCapture.prefill("R47c").decoded))
    }

    @Test("An empty selection, once trimmed, changes nothing", arguments: ["", "  ", " \n\t "])
    func emptySelection(selection: String) {
        #expect(format(Self.single, selection, bold: false) == Self.single)
        #expect(format(Self.captured, selection, bold: true) == Self.captured)
    }

    @Test("The selection is trimmed of whitespace and newlines")
    func trimsSelection() {
        #expect(format(Self.single, " \ntout le monde \n", bold: false) == "[quotemsg=1,2,3]tout le monde[/quotemsg]\n")
    }

    @Test("Matching ignores case; the bolded text keeps the case it has in the message")
    func caseInsensitive() {
        #expect(format(Self.single, "TOUT LE MONDE", bold: true) == "[quotemsg=1,2,3]Bonjour [b]tout le monde[/b][/quotemsg]\n")
        #expect(format(Self.captured, "EDITED", bold: false) == "[quotemsg=1980875030,2,900002]EDITED[/quotemsg]\n")
    }

    @Test("Only the first occurrence is bolded (legacy ObjC replaced every case-sensitive one)")
    func firstOccurrenceOnly() {
        #expect(
            format("[quotemsg=1,2,3]Bonjour, bonjour[/quotemsg]\n", "bonjour", bold: true)
                == "[quotemsg=1,2,3][b]Bonjour[/b], bonjour[/quotemsg]\n"
        )
        #expect(
            format("[quotemsg=1,2,3]bonjour, bonjour[/quotemsg]\n", "bonjour", bold: true)
                == "[quotemsg=1,2,3][b]bonjour[/b], bonjour[/quotemsg]\n"
        )
    }

    @Test("Selection not found: one block is narrowed anyway, bolding changes nothing, several blocks change nothing")
    func selectionNotFound() {
        #expect(format(Self.single, "ailleurs", bold: false) == "[quotemsg=1,2,3]ailleurs[/quotemsg]\n")
        #expect(format(Self.single, "ailleurs", bold: true) == Self.single)
        #expect(format(Self.captured, "ailleurs", bold: false) == Self.captured)
        #expect(format(Self.captured, "ailleurs", bold: true) == Self.captured)
    }

    @Test("A selection over two blocks matches neither: the prefill is unchanged")
    func selectionOverTwoBlocks() {
        #expect(format(Self.captured, "line 2\n\nfixture-test 2", bold: false) == Self.captured)
        #expect(format(Self.captured, "line 2 fixture-test 2", bold: true) == Self.captured)
    }

    @Test("Captured multi-quote: a selection over two lines of the first block")
    func capturedFirstBlock() {
        #expect(
            format(Self.captured, "(CRLF)\nline 2", bold: true)
                == "[quotemsg=1980875029,1,900002]fixture-test 1, line 1 [b](CRLF)\nline 2[/b][/quotemsg]\n"
        )
        #expect(format(Self.captured, "line 1 (CRLF)", bold: false) == "[quotemsg=1980875029,1,900002]line 1 (CRLF)[/quotemsg]\n")
    }

    @Test("The selection is looked for in the quoted text, never in a tag")
    func tagsAreNotSearched() {
        #expect(format(Self.single, "2", bold: true) == Self.single)
        #expect(format(Self.single, "quotemsg", bold: true) == Self.single)
        // Both tags hold the author's number, no quoted text does (legacy matched the first block by its tag).
        #expect(format(Self.captured, "900002", bold: true) == Self.captured)
        #expect(format(Self.captured, "900002", bold: false) == Self.captured)
    }

    @Test("A selection is never matched inside a tag in the text: a link's label is bolded, not its attribute")
    func innerTagsAreNotSearched() {
        let link = "[quotemsg=1,2,3]Voir [url=https://example.org]example.org[/url][/quotemsg]\n"
        #expect(
            format(link, "example.org", bold: true)
                == "[quotemsg=1,2,3]Voir [url=https://example.org][b]example.org[/b][/url][/quotemsg]\n"
        )
        #expect(format(link, "https", bold: true) == link)
        // Several blocks: the block whose visible text holds the selection, not one whose tag does.
        let blocks = "[quotemsg=1,2,3]Lien [url=https://example.org]ici[/url][/quotemsg]\n"
            + "[quotemsg=4,5,6]example.org en clair[/quotemsg]\n"
        #expect(format(blocks, "example.org", bold: false) == "[quotemsg=4,5,6]example.org[/quotemsg]\n")
    }

    @Test("Tags are kept as served, never rebuilt")
    func tagsKeptAsServed() {
        let upper = "[QUOTEMSG=1,2,3]Bonjour tout le monde[/QUOTEMSG]\n"
        #expect(format(upper, "tout", bold: false) == "[QUOTEMSG=1,2,3]tout[/QUOTEMSG]\n")
        let large = "[quotemsg=9223372036854775807,40,4294967297]Bonjour[/quotemsg]\n"
        #expect(format(large, "Bonjour", bold: false) == large)
    }

    @Test("Bolding one block keeps what surrounds it and ends the prefill with a line break")
    func boldKeepsSurroundings() {
        #expect(format("[quotemsg=1,2,3]Bonjour[/quotemsg]", "jour", bold: true) == "[quotemsg=1,2,3]Bon[b]jour[/b][/quotemsg]\n")
        #expect(format("\n[quotemsg=1,2,3]Bonjour[/quotemsg]\n\n", "jour", bold: true) == "\n[quotemsg=1,2,3]Bon[b]jour[/b][/quotemsg]\n\n")
    }

    @Test("A prefill without a well-formed block is returned unchanged", arguments: [
        "Bonjour tout le monde", "[quotemsg=1,2]Bonjour[/quotemsg]", "[quotemsg=1,2,3]Bonjour", "[quote]Bonjour[/quote]"
    ])
    func noBlock(prefill: String) {
        #expect(format(prefill, "Bonjour", bold: false) == prefill)
        #expect(format(prefill, "Bonjour", bold: true) == prefill)
    }

    // MARK: - Brackets shown as text (#1242)

    /// Two quoted messages, the first one with no text in common with the second unless a test says so.
    private static func pair(_ first: String, _ second: String = "autre") -> String {
        "[quotemsg=1,2,3]\(first)[/quotemsg]\n[quotemsg=4,5,6]\(second)[/quotemsg]\n"
    }

    @Test("[fixed] and [code=<lang>] show their brackets: a selection holding one is found", arguments: [
        ("[fixed]\nvoir [url=https://example.org]ici[/url]\n[/fixed]", "voir [url=https://example.org]ici[/url]"),
        ("[code=javascript]\nx [b]y[/b]\n[/code]", "x [b]y[/b]"),
        ("[code=c]a[i] = 1;[/code]", "a[i] = 1;"),
        ("[code]a[1] = 1;[/code]", "a[1] = 1;"),
        ("[cpp]\nint a[10];\n[/cpp]", "int a[10];"),
        ("[code]voir [color=red][/code]", "voir [color=red]")
    ])
    func shownBracketsAreFound(source: String, selection: String) {
        let second = format(Self.pair("autre", source), selection, bold: false)
        #expect(second == "[quotemsg=4,5,6]\(selection)[/quotemsg]\n")
    }

    @Test("A bracket that is a tag stays one: outside a block, rendered in [code] and [cpp], or in a doubtful block", arguments: [
        ("voir [url=https://example.org]ici[/url]", "[url=https://example.org]ici"),
        ("[code]voir [url=https://example.org]ici[/url][/code]", "[url=https://example.org]ici"),
        ("[cpp]x [b]y[/b][/cpp]", "x [b]y"),
        // `i` is also the italic tag: not told apart from an index.
        ("[cpp]a[i] = 1;[/cpp]", "a[i] = 1;"),
        ("a[1] = 1;", "a[1] = 1;"),
        // HFR renders a `[cpp]` inside `[fixed]` as code, and `[B]` is text: neither block is read as raw.
        ("[fixed][cpp]x [b]y[/b][/cpp][/fixed]", "x [b]y"),
        ("[code]x [fixed]y [b]z[/b][/fixed][/code]", "y [b]z"),
        ("[FIXED]x [b]y[/b][/FIXED]", "x [b]y"),
        ("[fixed=x]x [b]y[/b][/fixed]", "x [b]y"),
        ("[code=]x [b]y[/b][/code]", "x [b]y"),
        // The block `[fixed=x]` opens is skipped whole, the one inside it included.
        ("[fixed=x][code]a[1][/code][/fixed]", "a[1]"),
        // What stays a tag in [code] and [cpp] (`isKnownTag`), in any letter case.
        ("[code]x[*]y[/code]", "x[*]y"),
        ("[code]x [I]y[/code]", "x [I]y"),
        ("[code]x [u]y[/code]", "x [u]y"),
        ("[code]x [strike]y[/code]", "x [strike]y"),
        ("[code]x [email]y[/code]", "x [email]y"),
        ("[code]x [img]y[/code]", "x [img]y"),
        ("[code]x [quote]y[/code]", "x [quote]y"),
        ("[code]x [quotemsg=1,1,1]y[/code]", "x [quotemsg=1,1,1]y"),
        ("[fixed]x [b]y[/b]", "x [b]y"),
        // Over a block's own tag: the reader does not show it (#331).
        ("avant [fixed]dedans[/fixed]", "avant [fixed]dedans"),
        ("[fixed]dedans[/fixed] apres", "dedans[/fixed] apres")
    ])
    func tagsStayTags(source: String, selection: String) {
        let prefill = Self.pair(source)
        #expect(format(prefill, selection, bold: false) == prefill)
        #expect(format(prefill, selection, bold: true) == prefill)
    }

    @Test("A selection shown twice: the first block that shows it is quoted, raw or not")
    func shownTwice() {
        let raw = "[fixed]t[0] un[/fixed]"
        #expect(format(Self.pair(raw, "[code]t[0] deux[/code]"), "t[0]", bold: false) == "[quotemsg=1,2,3]t[0][/quotemsg]\n")
        #expect(format(Self.pair("[fixed]mot[/fixed]", "mot"), "mot", bold: false) == "[quotemsg=1,2,3]mot[/quotemsg]\n")
        #expect(format(Self.pair("[fixed][b]gras[/b][/fixed]", "b"), "[b]", bold: false) == "[quotemsg=1,2,3][b][/quotemsg]\n")
    }

    @Test("Bolding: a shown bracket is bolded in [code] and [cpp]; a selection holding one is not in [fixed] or [code=<lang>]")
    func boldAroundBrackets() {
        #expect(
            format("[quotemsg=1,2,3][code]a[1] = 1; a[1][/code][/quotemsg]", "a[1]", bold: true)
                == "[quotemsg=1,2,3][code][b]a[1][/b] = 1; a[1][/code][/quotemsg]\n"
        )
        for block in ["[fixed]a[1][/fixed]", "[code=c]a[1][/code]"] {
            let prefill = "[quotemsg=1,2,3]\(block)[/quotemsg]\n"
            #expect(format(prefill, "a[1]", bold: true) == prefill)
        }
        // A selection with no bracket is bolded there as before, although that [b] is shown as text (legacy too).
        #expect(
            format("[quotemsg=1,2,3][fixed]mot[/fixed][/quotemsg]", "mot", bold: true)
                == "[quotemsg=1,2,3][fixed][b]mot[/b][/fixed][/quotemsg]\n"
        )
        // The second block's occurrence can be bolded, the first one's cannot.
        #expect(
            format(Self.pair("[fixed]a[1][/fixed]", "[code]a[1][/code]"), "a[1]", bold: true)
                == "[quotemsg=4,5,6][code][b]a[1][/b][/code][/quotemsg]\n"
        )
    }

    @Test("[code] and [cpp]: bolding never cuts a colour or a spoiler tag, their text is bolded", arguments: [
        ("[cpp][#ff0000]offre[/#ff0000][/cpp]", "ff", "[cpp][#ff0000]o[b]ff[/b]re[/#ff0000][/cpp]"),
        ("[code][spoiler]oil[/spoiler][/code]", "oil", "[code][spoiler][b]oil[/b][/spoiler][/code]")
    ])
    func colourAndSpoilerStayTags(source: String, selection: String, expected: String) {
        let prefill = "[quotemsg=1,2,3]\(source)[/quotemsg]\n"
        #expect(format(prefill, selection, bold: true) == "[quotemsg=1,2,3]\(expected)[/quotemsg]\n")
    }

    // MARK: - Bounded work (#1242)

    /// Prefills `count` repeats long, of text a member can post, each with a selection that bolds nothing in it. The two
    /// shapes that load the forward passes are longer (16x and 8x): at 1,000 and 4,000 repeats, a pass that starts over
    /// at each step stays under the allowance.
    private static func shapes(_ count: Int) -> [(prefill: String, selection: String)] {
        func one(_ text: String) -> String { "[quotemsg=1,2,3]\(text)[/quotemsg]\n" }
        func repeated(_ text: String, _ times: Int = count) -> String { String(repeating: text, count: times) }
        return [
            (one(repeated("[fixed]")), "absent"),
            (one(repeated("[code=c]")), "absent"),
            // Many closed blocks: each opening looks for its close from where the last one did (`pairs`).
            (one(repeated("[fixed]x[/fixed]", count * 16)), "absent"),
            (one("[cpp]" + repeated("a[1] [b]") + "[/cpp]"), "absent"),
            (one("x") + repeated("[quotemsg=1,2,3]"), "absent"),
            // Found in every tag, so each occurrence is checked against the tags, from the last one reached (`visibleRange`).
            (one(repeated("[a]", count * 8)), "a")
        ]
    }

    @Test("One forward pass: each shape costs about 4x more at 4x the size (asserted under 6x plus half a second)")
    func linearWork() {
        /// This thread's CPU time, not the clock on the wall, as `HFRBBCodeWriterTests.linearWork` (#1740).
        func cpuTime() -> Duration {
            var now = timespec()
            clock_gettime(CLOCK_THREAD_CPUTIME_ID, &now)
            return .seconds(now.tv_sec) + .nanoseconds(now.tv_nsec)
        }
        func time(_ prefill: String, _ selection: String) -> Duration {
            var best = Duration.seconds(1_000)
            for _ in 0..<2 {
                let start = cpuTime()
                // « gras » looks for the selection, so the whole text is read, one block or several.
                let result = format(prefill, selection, bold: true)
                best = min(best, cpuTime() - start)
                #expect(result == prefill)
            }
            return best
        }
        for (small, large) in zip(Self.shapes(1_000), Self.shapes(4_000)) {
            let smallTime = time(small.prefill, small.selection), largeTime = time(large.prefill, large.selection)
            #expect(largeTime < smallTime * 6 + .milliseconds(500), "\(large.prefill.prefix(40))… \(smallTime) then \(largeTime)")
        }
    }
}
