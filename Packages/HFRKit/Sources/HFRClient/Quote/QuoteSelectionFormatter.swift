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
        let pattern = /(\[quotemsg=[0-9]+,[0-9]+,[0-9]+\])(.*?)(\[\/quotemsg\])/.ignoresCase().dotMatchesNewlines()
        let blocks = prefill.matches(of: pattern)
        if blocks.count > 1 {
            let shows = { (text: Substring) in visibleRange(of: selected, in: String(text), bold: bold) != nil }
            guard let block = blocks.first(where: { shows($0.output.2) }) else { return prefill }
            let (_, opening, text, closing) = block.output
            let formatted = bold ? bolded(String(text), selection: selected) ?? String(text) : selected
            return String(opening) + formatted + String(closing) + "\n"
        }
        guard let block = blocks.first else { return prefill }
        let (_, opening, text, closing) = block.output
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
        var start = text.startIndex
        while let range = text.range(of: selection, options: .caseInsensitive, range: start..<text.endIndex) {
            if !tags.contains(where: { $0.overlaps(range) }) { return range }
            start = text.index(after: range.lowerBound)
        }
        return nil
    }

    /// The brackets of `text` that are tags: all of them, except those a closed raw block shows as text (#1242).
    /// - `[fixed]` and `[code=<lang>]` show every bracket (`R1739a`). `bold` still skips them there: the `[b]` it adds
    ///   would be shown as text too.
    /// - `[code]` and `[cpp]` render the tags HFR knows (`R1739a`, `R443n`) and show any other bracket, as in `a[1]`.
    /// - A block that holds another block's opening tag is left as before: HFR may render it another way (`R443n`).
    private static func tags(in text: String, bold: Bool) -> [Range<String.Index>] {
        var tags = text.matches(of: /\[[^\[\]]*\]/).map(\.range)
        // Case-sensitive: HFR leaves `[B]` as text (`R443n`), so an upper-case block tag is not trusted either.
        for block in text.matches(of: /\[(fixed|cpp|code)(=[^\[\]]+)?\](.*?)\[\/\1\]/.dotMatchesNewlines()) {
            let (_, name, language, content) = block.output
            guard name == "code" || language == nil, content.firstMatch(of: /\[(fixed|cpp|code)[=\]]/) == nil else { continue }
            let isRaw = name == "fixed" || language != nil
            if isRaw && bold { continue }
            tags.removeAll { tag in
                content.startIndex <= tag.lowerBound && tag.upperBound <= content.endIndex && (isRaw || !isKnownTag(text[tag]))
            }
        }
        return tags
    }

    /// Whether `bracket` is written as a BBCode tag HFR renders (HFR-PROTOCOL §6c, `R443`, `R955`).
    private static func isKnownTag(_ bracket: Substring) -> Bool {
        let tag = /\[(\*|\/?(b|i|u|strike|url|email|img|quote|quotemsg|citation|nom|spoiler|fixed|code|cpp|#[0-9a-f]+)(=.*)?)\]/
        return bracket.wholeMatch(of: tag.ignoresCase()) != nil
    }
}
