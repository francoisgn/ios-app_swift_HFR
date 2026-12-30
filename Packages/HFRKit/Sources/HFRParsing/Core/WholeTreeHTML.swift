// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import SwiftSoup

/// The inner HTML of a parsed element, written so that a second parse gives the same tree (#317).
///
/// Works around SwiftSoup 2.14.3: without pretty-printing, `html()` copies the page's own bytes for an element whose end tag it
/// read, from its start tag to its end tag (`Node.rawSourceSlice`). HFR writes crossed tags crossed
/// (`<span class="u"><strong>x</span></strong>`, `R41a` → `R20`): the bytes of the `span` hold the `<strong>` and not its end
/// tag, which is lost when the parent is not copied whole too (the last `<p>`, which HFR never closes). A second parse then
/// put `<strong>` back around everything that follows the pair, one level deeper per pair: text in bold that a browser does
/// not show so, and a time that grew with the square of the pairs. SwiftSoup 2.15.1 keeps the end tag of such a pair, but not of
/// a tag that crosses a bullet or a block (`<strike>a</p><ul><li>b</strike>`): this is still needed there.
enum WholeTreeHTML {
    /// The deepest nesting left to SwiftSoup's copy, whose stack grows with it; the stack of the writing from the tree does not. The
    /// deepest captured message has 35 levels.
    private static let deepestCopied = 512

    /// The inner HTML of `element`: as SwiftSoup copies it when its tags nest, else, or beyond `deepestCopied` levels, written
    /// from the tree, every element with both its tags. The stack does not grow with the nesting. Nil on a backend failure.
    static func inner(of element: Element) -> String? {
        if !isDeeper(than: deepestCopied, element) {
            guard let copied = try? element.html() else { return nil }
            guard !tagsNest(in: copied) else { return copied }
        }
        // A copied node has no source bytes, so it is written from the tree; the shell is there for its output settings.
        let shell = Document.createShell("")
        shell.outputSettings().prettyPrint(pretty: false)
        guard let body = shell.body(), let copy = element.copy() as? Element, (try? body.appendChild(copy)) != nil else { return nil }
        return try? copy.html()
    }

    /// Whether `element` has more than `levels` levels of nodes under it, read level by level.
    private static func isDeeper(than levels: Int, _ element: Element) -> Bool {
        var level = element.getChildNodes()
        for _ in 0..<levels {
            guard !level.isEmpty else { return false }
            level = level.flatMap { $0.getChildNodes() }
        }
        return !level.isEmpty
    }

    /// Elements without an end tag.
    private static let void: Set<String> = [
        "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr"
    ]
    /// Elements whose end tag HTML lets out: a missing one changes nothing, and none is a formatting element to reopen.
    private static let optionalEnd: Set<String> = ["p", "li", "tbody", "thead", "tfoot", "tr", "td", "th", "dd", "dt", "option"]

    /// Whether every end tag of `html` closes the last element still open, and none stays open; the elements of `optionalEnd`
    /// are left out. One pass over the bytes. A wrong « no » only costs the writing from the tree.
    static func tagsNest(in html: String) -> Bool {
        let bytes = Array(html.utf8)
        var open: [String] = []
        var index = 0
        while let start = bytes[index...].firstIndex(of: UInt8(ascii: "<")) {
            index = start + 1
            let isEnd = index < bytes.count && bytes[index] == UInt8(ascii: "/")
            if isEnd { index += 1 }
            let nameStart = index
            while index < bytes.count, isNameByte(bytes[index]) { index += 1 }
            // `<` as text, a comment, a declaration: not a tag.
            guard index > nameStart, let name = String(bytes: bytes[nameStart..<index], encoding: .utf8)?.lowercased() else { continue }
            index = endOfTag(in: bytes, from: index)
            guard !void.contains(name), !optionalEnd.contains(name) else { continue }
            if !isEnd {
                open.append(name)
            } else if open.popLast() != name {
                return false
            }
        }
        return open.isEmpty
    }

    private static func isNameByte(_ byte: UInt8) -> Bool {
        switch byte {
        case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "A")...UInt8(ascii: "Z"), UInt8(ascii: "0")...UInt8(ascii: "9"): true
        default: false
        }
    }

    /// The index after the `>` that ends the tag; a `>` inside a quoted attribute value does not.
    private static func endOfTag(in bytes: [UInt8], from start: Int) -> Int {
        var quote: UInt8?
        for index in start..<bytes.count {
            let byte = bytes[index]
            if let open = quote {
                if byte == open { quote = nil }
            } else if byte == UInt8(ascii: "\"") || byte == UInt8(ascii: "'") {
                quote = byte
            } else if byte == UInt8(ascii: ">") {
                return index + 1
            }
        }
        return bytes.count
    }
}
