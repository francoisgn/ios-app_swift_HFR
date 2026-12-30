// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors and the legacy authors in CREDITS.md

import Foundation

/// Narrows HFR's quote prefill to the text the user selected in the message, or bolds that text in it: a port of
/// `ReplyQuoteSelectionFormatter` (`MessagesView.swift:36-109`; ObjC `QuoteMessageViewController.m:459-525`).
///
/// The `[quotemsg=…]` tags stay HFR's, as served: legacy Swift rebuilt the opening tag from its three numbers, and legacy
/// ObjC through `int`, which wraps on large message numbers. The selection is looked for in the text of the blocks
/// only, outside every BBCode tag: legacy also searched the tags, so selecting "2" could bold a digit inside
/// `[quotemsg=…]`, and a link's label could be bolded inside its `[url=…]` attribute. A bracket the reader shows as text
/// is not a tag (``tags(in:bold:)``).
public enum QuoteSelectionFormatter {
    /// The prefill for `selection`; `bold` keeps the whole quote with the selection in `[b]…[/b]`.
    ///
    /// - One block: without `bold`, its text becomes the selection, which is not looked for (it is read on the rendered
    ///   message, whose text is not the BBCode: smileys, links); with `bold`, the first occurrence of the selection,
    ///   case-insensitive, is wrapped, and the prefill is returned unchanged when there is none.
    /// - Several blocks (multi-quote): the first block whose text holds the selection, case-insensitive, is returned
    ///   alone, narrowed or bolded; when none holds it (a selection over two messages), the prefill is unchanged.
    /// - An empty selection (once whitespace and newlines are trimmed), or a prefill without block, changes nothing.
    public static func format(_ prefill: String, selection: String, bold: Bool) -> String {
        let selected = selection.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !selected.isEmpty else { return prefill }
        let blocks = quoteBlocks(in: prefill)
        if blocks.count > 1 {
            let shows = { (text: Substring) in visibleRange(of: selected, in: String(text), bold: bold) != nil }
            guard let block = blocks.first(where: { shows(prefill[$0.text]) }) else { return prefill }
            let text = String(prefill[block.text])
            let formatted = bold ? bolded(text, selection: selected) ?? text : selected
            return String(prefill[block.opening]) + formatted + String(prefill[block.closing]) + "\n"
        }
        guard let block = blocks.first else { return prefill }
        let (opening, text, closing) = (prefill[block.opening], prefill[block.text], prefill[block.closing])
        guard bold else { return String(opening) + selected + String(closing) + "\n" }
        guard let formatted = bolded(String(text), selection: selected) else { return prefill }
        var result = prefill
        result.replaceSubrange(text.startIndex..<text.endIndex, with: formatted)
        return result.hasSuffix("\n") ? result : result + "\n"
    }

    /// `text` with the first visible case-insensitive occurrence of `selection` wrapped in `[b]…[/b]`, as typed in the message.
    private static func bolded(_ text: String, selection: String) -> String? {
        guard let range = visibleRange(of: selection, in: text, bold: true) else { return nil }
        return text.replacingCharacters(in: range, with: "[b]" + text[range] + "[/b]")
    }

    /// The first case-insensitive occurrence of `selection` in `text` that overlaps no BBCode tag. The selection is read on
    /// the rendered message, so it is never a tag's text: in `[url=https://example.org]example.org[/url]` the label is
    /// meant, not the attribute.
    private static func visibleRange(of selection: String, in text: String, bold: Bool) -> Range<String.Index>? {
        let tags = tags(in: text, bold: bold)
        var next = tags.startIndex
        var start = text.startIndex
        while let range = text.range(of: selection, options: .caseInsensitive, range: start..<text.endIndex) {
            // Tags and occurrences both go forward: a tag left behind is never looked at again.
            while next < tags.endIndex, tags[next].upperBound <= range.lowerBound { next += 1 }
            if next == tags.endIndex || tags[next].lowerBound >= range.upperBound { return range }
            start = text.index(after: range.lowerBound)
        }
        return nil
    }

    /// The brackets of `text` that are tags: all of them, except those a closed raw block shows as text (#1242).
    /// - `[fixed]` and `[code=<lang>]` show every bracket (`R1739a`). With `bold` they all stay tags there, since the
    ///   `[b]` added would be shown as text too: a selection holding a bracket is not bolded. One holding none still is,
    ///   as legacy did, and its `[b]` is shown as text.
    /// - In `[code]` and `[cpp]`, the tags of ``isKnownTag(_:)`` stay tags and any other bracket is text, as in `a[1]`.
    ///   A cautious choice: captured are `[url]` in `[cpp]` (`R1739a`) and `[b]` in `[code]` (`R443j`), not the rest.
    /// - A block that holds the opening tag of a raw block is left as before: HFR may render it another way (`R443n`).
    private static func tags(in text: String, bold: Bool) -> [Range<String.Index>] {
        let all = brackets(in: text)
        // Case-sensitive: HFR leaves `[B]` as text (`R443n`), so an upper-case block tag is not trusted either.
        let blocks = pairs(all.count, opening: { rawOpening(text[all[$0]]) }, closing: { rawClosing(text[all[$0]]) })
        let rawOpenings = text.matches(of: /\[(fixed|cpp|code)[=\]]/).map(\.range.lowerBound)
        var nextRawOpening = rawOpenings.startIndex
        var tags: [Range<String.Index>] = []
        var copied = all.startIndex
        for block in blocks {
            let contentStart = all[block.opening].upperBound
            while nextRawOpening < rawOpenings.endIndex, rawOpenings[nextRawOpening] < contentStart { nextRawOpening += 1 }
            if nextRawOpening < rawOpenings.endIndex, rawOpenings[nextRawOpening] < all[block.closing].lowerBound { continue }
            let hasLanguage = text[all[block.opening]].contains("=")
            guard block.name == "code" || !hasLanguage else { continue }
            let isRaw = block.name == "fixed" || hasLanguage
            if isRaw && bold { continue }
            tags += all[copied...block.opening]
            if !isRaw { tags += all[(block.opening + 1)..<block.closing].filter { isKnownTag(text[$0]) } }
            copied = block.closing
        }
        tags += all[copied...]
        return tags
    }

    /// Every `[…]` of `text` with no bracket inside, in order.
    private static func brackets(in text: String) -> [Range<String.Index>] {
        text.matches(of: /\[[^\[\]]*\]/).map(\.range)
    }

    /// An opening bracket and its closing one, as positions among the brackets of a text.
    private struct Pair {
        let name: Substring
        let opening: Int
        let closing: Int
    }

    /// Every opening bracket with the first closing bracket of its name after it, left to right, a pair never starting
    /// inside another; an opening without close stays alone. One forward pass, the next close of each name remembered,
    /// so the cost is linear whatever member text holds (ADR 0014, "Bounded work").
    private static func pairs(_ count: Int, opening: (Int) -> Substring?, closing: (Int) -> Substring?) -> [Pair] {
        var closes: [Substring: [Int]] = [:]
        for index in 0..<count {
            if let name = closing(index) { closes[name, default: []].append(index) }
        }
        var passed: [Substring: Int] = [:]
        var pairs: [Pair] = []
        var index = 0
        while index < count {
            if let name = opening(index), let candidates = closes[name] {
                var next = passed[name, default: 0]
                while next < candidates.count, candidates[next] < index { next += 1 }
                passed[name] = next
                if next < candidates.count {
                    pairs.append(Pair(name: name, opening: index, closing: candidates[next]))
                    index = candidates[next]
                }
            }
            index += 1
        }
        return pairs
    }

    /// The ranges of one quote block: its two tags, and the text between them.
    private struct QuoteBlock {
        let opening: Range<String.Index>
        let text: Range<String.Index>
        let closing: Range<String.Index>
    }

    /// The `[quotemsg=…]…[/quotemsg]` blocks of `prefill`, in any letter case.
    private static func quoteBlocks(in prefill: String) -> [QuoteBlock] {
        let all = brackets(in: prefill)
        let blocks = pairs(
            all.count,
            opening: { isQuoteOpening(prefill[all[$0]]) ? "quotemsg" : nil },
            closing: { prefill[all[$0]].lowercased() == "[/quotemsg]" ? "quotemsg" : nil }
        )
        return blocks.map { block in
            let (opening, closing) = (all[block.opening], all[block.closing])
            return QuoteBlock(opening: opening, text: opening.upperBound..<closing.lowerBound, closing: closing)
        }
    }

    /// Whether `bracket` is `[quotemsg=<digits>,<digits>,<digits>]`.
    private static func isQuoteOpening(_ bracket: Substring) -> Bool {
        let inner = bracket.dropFirst().dropLast()
        guard inner.prefix(9).lowercased() == "quotemsg=" else { return false }
        let numbers = inner.dropFirst(9).split(separator: ",", omittingEmptySubsequences: false)
        return numbers.count == 3 && numbers.allSatisfy { !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }
    }

    /// The name of the raw block `bracket` opens: `[fixed]`, `[cpp]`, `[code]` or `[code=<lang>]`.
    private static func rawOpening(_ bracket: Substring) -> Substring? {
        let inner = bracket.dropFirst().dropLast()
        let name = inner.prefix { $0 != "=" }
        // `[fixed=x]` and `[cpp=x]` count too: the block they open is skipped whole, not read.
        return rawNames.contains(name) && inner.count != name.count + 1 ? name : nil
    }

    private static func rawClosing(_ bracket: Substring) -> Substring? {
        let inner = bracket.dropFirst().dropLast()
        return inner.hasPrefix("/") && rawNames.contains(inner.dropFirst()) ? inner.dropFirst() : nil
    }

    private static let rawNames: Set<Substring> = ["fixed", "cpp", "code"]

    private static let knownTags: Set<String> = [
        "b", "i", "u", "strike", "url", "email", "img", "quote", "quotemsg", "spoiler"
    ]

    /// Whether `bracket` is written as an inline, link, image, list-item, colour, spoiler or quote tag (HFR-PROTOCOL §6c,
    /// `R443`): `[*]`, a name of ``knownTags`` in any letter case, closing or not, with or without a `=…` on one line, or
    /// `#` and 3 or 6 hex digits, closing or not (`[#ff0000]`).
    private static func isKnownTag(_ bracket: Substring) -> Bool {
        let inner = bracket.dropFirst().dropLast()
        if inner == "*" { return true }
        let tag = inner.hasPrefix("/") ? inner.dropFirst() : inner
        if tag.first == "#" {
            let digits = tag.dropFirst()
            return (digits.count == 3 || digits.count == 6) && digits.allSatisfy { $0.isASCII && $0.isHexDigit }
        }
        let name = tag.prefix { $0 != "=" }
        return knownTags.contains(name.lowercased()) && !tag.dropFirst(name.count).contains(where: \.isNewline)
    }
}
