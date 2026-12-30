// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import Testing
@testable import HFRNetwork

/// #773: the pages of a category's list asked at the canonical path HFR served (`R121e`, `R278a`: 301 from `forum1.php`).
struct HFREndpointServedTopicListTests {
    private let category = CategoryID.forum(22)

    private func request(_ page: Int, served: String?, category: CategoryID? = nil) throws -> String {
        try HFREndpoint.topicList(category: category ?? self.category, page: page, servedAt: served.flatMap(URL.init(string:)))
            .url.absoluteString
    }

    private func idForm(_ page: Int) -> String {
        "https://forum.hardware.fr/forum1.php?config=hfr.inc&cat=22&page=\(page)&subcat=&owntopic=0"
    }

    @Test(arguments: [
        "https://forum.hardware.fr/hfr/reseauxpersosoho/liste_sujet-1.htm",
        "https://forum.hardware.fr/hfr/reseauxpersosoho/liste_sujet-37.htm",
        // `?page=` is ignored by HFR on the path form (`R278c`): only the path counts.
        "https://forum.hardware.fr/hfr/reseauxpersosoho/liste_sujet-1.htm?page=9"
    ])
    func aServedPageOfTheCategoryGivesItsPathWithThePageChanged(served: String) throws {
        #expect(try request(2, served: served) == "https://forum.hardware.fr/hfr/reseauxpersosoho/liste_sujet-2.htm")
    }

    /// HFR answers that path with an empty list, where the id form's 301 leads too (`R1146a`, `R1146b`, `cat=32`).
    @Test func aPagePastTheEndKeepsThePath() throws {
        let served = "https://forum.hardware.fr/hfr/ia/liste_sujet-1.htm"
        #expect(try request(9999, served: served, category: .forum(32)) == "https://forum.hardware.fr/hfr/ia/liste_sujet-9999.htm")
    }

    @Test(arguments: [
        nil,
        "http://forum.hardware.fr/hfr/reseauxpersosoho/liste_sujet-1.htm",
        "https://example.com/hfr/reseauxpersosoho/liste_sujet-1.htm",
        "https://forum.hardware.fr:8443/hfr/reseauxpersosoho/liste_sujet-1.htm",
        "https://user@forum.hardware.fr/hfr/reseauxpersosoho/liste_sujet-1.htm",
        // Another category, one of its sub-forums, a category the catalogue does not know.
        "https://forum.hardware.fr/hfr/Discussions/liste_sujet-1.htm",
        "https://forum.hardware.fr/hfr/reseauxpersosoho/FAI/liste_sujet-1.htm",
        "https://forum.hardware.fr/hfr/inconnu/liste_sujet-1.htm",
        // Not a list page.
        "https://forum.hardware.fr/forum1.php?config=hfr.inc&cat=22&page=1&subcat=&owntopic=1",
        "https://forum.hardware.fr/hfr/reseauxpersosoho/liste_sujet-0.htm",
        "https://forum.hardware.fr/hfr/reseauxpersosoho/liste_sujet-1.htm/x",
        "https://forum.hardware.fr/x/hfr/reseauxpersosoho/liste_sujet-1.htm",
        "https://forum.hardware.fr/hfr/reseauxpersosoho/x-sujet_1_1.htm"
    ] as [String?])
    func anyOtherURLKeepsTheIdForm(served: String?) throws {
        #expect(try request(2, served: served) == idForm(2))
    }

    @Test func aPageBelowOneOrPrivateMessagesAreRefused() {
        #expect(throws: NetworkError.self) { try request(0, served: "https://forum.hardware.fr/hfr/reseauxpersosoho/liste_sujet-1.htm") }
        #expect(throws: NetworkError.self) { try request(1, served: nil, category: .privateMessages) }
    }
}
