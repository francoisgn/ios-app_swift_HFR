// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import Testing
@testable import HFRParsing

/// The rewritten edit link in a message's toolbar (#1174); its own file, the suite is at its length limit.
extension MessageActionsParserTests {
    /// The decoded shape of the toolbar, Mac capture (#1174), with made-up values, not a fixture: message 9 on page 12 of topic
    /// 9900003, in the forum and category of `R83` (`Programmation`, 10).
    static func rewrittenEdit(_ link: String) -> String {
        "<span class=\"\(ObfuscatedURL.encode(link, prefix: .noClass))\"><img title=\"Editer le message\" alt=\"edit\" src=\"e.gif\" />"
            + "</span><a rel=\"nofollow\" href=\"\(link)\" onclick=\"edit_in('hfr.inc','10',9900003,9,''); return false\">"
            + "<img alt=\"Edition rapide\" src=\"i.gif\" /></a>"
    }

    @Test("#1174: the rewritten edit link of a topic without a sub-category, for this block's message only")
    func rewrittenEditLink() throws {
        let link = "/hfr/Programmation/editer-9900003-9-12.htm#formulaire"
        #expect(try Self.actions(toolbar: Self.rewrittenEdit(link)).editURL?.absoluteString == "https://forum.hardware.fr" + link)
        for other in [
            "/hfr/Programmation/editer-9900003-8-12.htm#formulaire", "/hfr/Programmation/editer-9900003-9-12-0.htm",
            "/hfr/Programmation/citer-9900003-9-12-0.htm", "/hfr/Programmation/editer-9900003-9-12.htm?numreponse=9",
            "https://evil.example/hfr/Programmation/editer-9900003-9-12.htm"
        ] {
            #expect(try Self.actions(toolbar: Self.rewrittenEdit(other)).editURL == nil, "\(other)")
        }
    }

    @Test("#1174: a rewritten edit link posted in the message body never becomes the action, nor replaces HFR's")
    func rewrittenEditLinkInTheBody() throws {
        let posted = Self.rewrittenEdit("/hfr/Programmation/editer-9900004-9-1.htm")
        let date = "<div class=\"left\">Posté le 01-01-2020&nbsp;à&nbsp;10:00:00</div>"
        #expect(try Self.actions(toolbar: date, body: posted) == MessageActions())
        #expect(try Self.actions(toolbar: date, body: "<div class=\"toolbar\">\(posted)</div>") == MessageActions())
        let own = Self.rewrittenEdit("/hfr/Programmation/editer-9900003-9-12.htm")
        #expect(try Self.actions(toolbar: own, body: posted).editURL?.path() == "/hfr/Programmation/editer-9900003-9-12.htm")
    }
}
