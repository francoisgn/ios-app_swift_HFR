// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRNetwork
import HFRParsing
import Testing

/// #865: the first page of a topic opened from a row that carries its canonical path is one request at that path, not
/// `forum2.php` and its redirects. Rows are read from the anonymous list `R04` and the logged-out search results `R50b`.
@Suite("First page of a row at its canonical path (#865)")
struct RowServedPageTests {
    static let lists = [("R04", "R04-list-cat13-p1-anon"), ("R50b", "R50b-search-results-no-cookie")]

    /// What the fetcher sends for page 1 of the row's topic, given the row's served page.
    private static func firstPageRequest(of row: TopicSummary) async throws -> URL {
        let topic = try #require(row.topicID)
        let transport = MockTransport { request throws(NetworkError) in
            HTTPResponse(statusCode: 200, url: request.url, body: Data())
        }
        let fetcher = PageFetcher(session: transport, anonymous: transport)
        _ = try await fetcher.topicPage(topic: topic, page: 1, servedAt: HFREndpoint.servedPage(of: row))
        return try #require(await transport.requests.first).url
    }

    @Test("Every row of an anonymous list and of a search result is asked for at its own path", arguments: lists)
    func theFirstPageIsAskedAtTheRowsPath(id: String, file: String) async throws {
        let finalURL = try #require(try Capture.meta(id).finalURL)
        let rows = try TopicListParser.parse(Capture.page(file), pageURL: finalURL).topics
        #expect(rows.count > 1)
        for row in rows {
            let url = try await Self.firstPageRequest(of: row)
            #expect(url.absoluteString == "https://forum.hardware.fr" + row.path, "\(row.path)")
            #expect(url.path().hasSuffix("-sujet_\(row.topicID?.topic ?? 0)_1.htm"), "\(url)")
        }
    }

    @Test("A row whose path is not a canonical page of its topic on the forum goes through forum2.php", arguments: [
        "/hfr/Discussions/Cuisine/pizza-maison-sujet_28564_1.htm",
        "https://example.org/hfr/Discussions/Cuisine/pizza-maison-sujet_28563_1.htm",
        "//example.org/hfr/Discussions/Cuisine/pizza-maison-sujet_28563_1.htm",
        "http://forum.hardware.fr/hfr/Discussions/Cuisine/pizza-maison-sujet_28563_1.htm",
        "/hfr/Discussions/Cuisine/pizza-maison-sujet_28563_1.htm?numreponse=75264969",
        "/forum2.php?config=hfr.inc&cat=13&post=28563&page=1"
    ])
    func otherPathsGoThroughForum2(path: String) async throws {
        let row = TopicSummary(topicID: TopicID(category: .forum(13), topic: 28_563), title: "Pizza", path: path)
        #expect(HFREndpoint.servedPage(of: row) == nil)
        let url = try await Self.firstPageRequest(of: row)
        #expect(url.path() == "/forum2.php")
    }

    @Test func aPrivateConversationAndARowWithoutATopicHaveNoServedPage() {
        let path = "/hfr/Discussions/Cuisine/pizza-maison-sujet_28563_1.htm"
        let conversation = TopicSummary(topicID: TopicID(category: .privateMessages, topic: 28_563), title: "MP", path: path)
        #expect(HFREndpoint.servedPage(of: conversation) == nil)
        #expect(HFREndpoint.servedPage(of: TopicSummary(title: "Nothing", path: path)) == nil)
    }
}
