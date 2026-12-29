// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import SwiftSoup

/// Entry point from an HTML string to the backend's document. Internal: SwiftSoup never leaves HFRParsing (ADR 0002).
enum HTMLDocumentLoader {
    /// Counts the parses, of a page or a fragment, made inside `$parseCounter`'s scope (tests, #1733): the work done, not the
    /// time it took.
    final class ParseCounter: @unchecked Sendable {
        /// Only read and written by the one task that runs inside the scope.
        private(set) var count = 0
        func record() { count += 1 }
    }

    /// Set by a test around the call it measures; nil in the app, where a parse only pays a task-local read.
    @TaskLocal static var parseCounter: ParseCounter?

    /// Parses a full page; backend failures become `ParsingError.malformedDocument`.
    static func document(from html: String) throws(ParsingError) -> Document {
        parseCounter?.record()
        do {
            // `SwiftSoup.parse` switches to the XML parser on a leading `<?xml`; HFR pages always need HTML rules.
            return try SwiftSoup.parseHTML(html)
        } catch {
            throw .malformedDocument
        }
    }

    /// Parses a fragment, a message's content, and gives its `body`; backend failures become `ParsingError.malformedDocument`.
    static func body(ofFragment html: String) throws(ParsingError) -> Element {
        parseCounter?.record()
        guard let body = (try? SwiftSoup.parseBodyFragment(html))?.body() else { throw .malformedDocument }
        return body
    }
}
