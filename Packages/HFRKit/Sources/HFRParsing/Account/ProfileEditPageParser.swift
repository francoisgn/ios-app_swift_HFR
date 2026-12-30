// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
// Logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn

import Foundation
import HFRModels
import SwiftSoup

/// Reads a profile edit page (`GET /user/editprofil.php?config=hfr.inc&page=N`, HFR-PROTOCOL R6).
///
/// Login fetches page 5 to learn the account's `hash_check` and avatar (`LoginService.swift:87-113`).
/// Captures `R55-p1`, `R55-p3` and `R55-p5` show that every page of the form carries the token twice
/// (the header search form and `form[name=ONSENFOU]`), so the same reader works on all of them.
public enum ProfileEditPageParser {
    /// Token and avatar of an edit page.
    ///
    /// The token is the first non-empty `hash_check` input value (legacy: first regex match,
    /// `LoginService.swift:100`). The avatar is the first `<img>` of the value cell of the row labelled "Avatar";
    /// legacy took the first `<img>` after any `profilCase3`, which would pick an unrelated image on a page
    /// whose avatar row is absent. Its `src` is resolved against the forum root and kept only when `https`/`http`.
    /// - Throws: `missingElement` when the page has no `hash_check` input, `invalidValue` when every one is empty
    ///   (logged-out pages print an empty token, `R01`).
    public static func parse(_ html: String) throws(ParsingError) -> ProfileEditPage {
        let document = try HTMLDocumentLoader.document(from: html)
        let hashCheck = try token(in: document)
        return ProfileEditPage(hashCheck: hashCheck, avatarURL: avatarURL(in: document))
    }

    /// The account's posts per page (`topicpp`), on profile page 3, the display settings (`R55-p3`, E19); legacy never
    /// reads it (no `topicpp` at 87fe0d1c).
    ///
    /// Nil is "no value": the input is empty (`R55-p3`, the only captured state) or holds something its two characters
    /// (`maxlength="2"`) cannot make a page size of. An empty value is served as 40 messages per page on the one captured
    /// account (user2: `R21`, same run; `R298b`, `R298d`, 2026-11-07). A set value and the range HFR accepts are not
    /// captured: the parser assumes neither.
    /// - Throws: as `parse` when the page has no token (a logged-out page says nothing of the account), `missingElement`
    ///   when it has no `topicpp` input (another page of the form).
    public static func postsPerPage(_ html: String) throws(ParsingError) -> Int? {
        let document = try HTMLDocumentLoader.document(from: html)
        _ = try token(in: document)
        guard let input = document.descendants(attribute: "name", matching: .exact("topicpp"))
            .first(where: { $0.tagName() == "input" })
        else { throw .missingElement("input name=topicpp") }
        let value = (try? input.attr("value")) ?? ""
        return value.count <= 2 ? PositiveInteger.parse(value) : nil
    }

    // MARK: - Implementation

    /// The first non-empty `hash_check` of the page: HFR prints one only for a logged-in session.
    private static func token(in document: Document) throws(ParsingError) -> String {
        let tokens = document.descendants(attribute: "name", matching: .exact("hash_check"))
            .filter { $0.tagName() == "input" }
        guard !tokens.isEmpty else { throw .missingElement("input name=hash_check") }
        let values = tokens.compactMap { try? $0.attr("value") }.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard let hashCheck = values.first(where: { !$0.isEmpty }) else { throw .invalidValue(field: "hash_check") }
        return hashCheck
    }

    /// `<img src>` inside the `profilCase3` cell of the `tr.profil` whose `profilCase2` label starts with "Avatar".
    private static func avatarURL(in document: Document) -> URL? {
        for row in document.descendants(matching: .classToken("profil")) where row.tagName() == "tr" {
            guard
                let label = row.firstDescendant(matching: .classToken("profilCase2")),
                let labelText = try? label.text(),
                labelText.replacing("\u{00A0}", with: " ").trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("Avatar"),
                let cell = row.firstDescendant(matching: .classToken("profilCase3"))
            else { continue }
            guard
                let image = (try? cell.getElementsByTag("img"))?.first(),
                let source = try? image.attr("src")
            else { return nil }
            return HFRURL.absolute(source)
        }
        return nil
    }
}
