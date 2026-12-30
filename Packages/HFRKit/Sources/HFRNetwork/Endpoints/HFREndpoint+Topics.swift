// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
// Logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn

import Foundation
import HFRModels

extension HFREndpoint {
    /// R2: the topic list of a forum (`ObjCForumTopicsLoaderWorker.m:36-89, 128-141`).
    ///
    /// The query is exactly `config, cat, page, subcat (empty), owntopic`, or, with `subcategory` (a sub-forum's numeric
    /// `subcat`), the longer query of `R603d`. Private messages use `privateMessages(page:)`.
    public static func topicList(
        category: CategoryID, subcategory: Int? = nil, filter: TopicListFilter = .all, page: Int = 1
    ) throws(NetworkError) -> HTTPRequest {
        try requirePage(page)
        guard let path = ForumCatalogue.topicListPath(categoryID: category, subcategory: subcategory, filter: filter, page: page) else {
            throw NetworkError.invalidRequest(reason: "private messages have their own list")
        }
        return try .get(url(path: path))
    }

    /// R2 asked from a page of the same category's list HFR already served (#773): `/hfr/<cat>/liste_sujet-<page>.htm`, one
    /// round trip instead of the 301 `forum1.php` costs with no filter (`R121e`, `R278a`), on a new connection. A page past the
    /// end is asked at that path too: it is where the 301 of the id form leads, and HFR serves it with no row (`R1146a`, `R1146b`).
    ///
    /// Only the unfiltered list of a whole category has this form (a filtered one is served at `forum1.php` in place, `R603d`).
    /// `served` counts only when it is a list page of this category on the forum origin (`https`, no port, no user info): any
    /// other URL gives the `forum1.php` request of `topicList(category:subcategory:filter:page:)`. The path is never built from
    /// ids: its segment is the one HFR served, checked against `ForumCatalogue`.
    public static func topicList(category: CategoryID, page: Int, servedAt served: URL?) throws(NetworkError) -> HTTPRequest {
        try requirePage(page)
        guard let served, let segment = listSegment(of: served, category: category) else {
            return try topicList(category: category, page: page)
        }
        return try .get(url(path: "/hfr/\(segment)/liste_sujet-\(page).htm"))
    }

    /// The `<cat>` segment of `served` when it is exactly `/hfr/<cat>/liste_sujet-<n>.htm` of `category` on the forum origin.
    private static func listSegment(of served: URL, category: CategoryID) -> Substring? {
        guard ForumOrigin.isForumPage(served),
              let match = served.path(percentEncoded: true).wholeMatch(of: /\/hfr\/([^\/]+)\/liste_sujet-[1-9][0-9]*\.htm/),
              ForumCatalogue.categoryID(forPath: "/hfr/\(match.output.1)/liste_sujet-1.htm") == category
        else { return nil }
        return match.output.1
    }

    /// R5: one page of a topic (`ObjCTopicPageWorker.m:14-43, 86-94`).
    ///
    /// Always `forum2.php?config=hfr.inc&cat=..&post=..&page=..`, which HFR redirects (301) to the canonical
    /// `/hfr/<forum>[/<sub-category>]/<slug>-sujet_<post>_<page>.htm` (HFR-PROTOCOL §6). The canonical path is never
    /// built from ids, because its sub-category segment cannot be derived; once a page was served, or from a list row that
    /// carries the path (`servedPage(of:)`), use `topicPage(topic:page:servedAt:)`. Redirects are followed, so the final URL
    /// tells the page (without `numreponse`, see below). `anchor` is the message number, added as the `#t<number>` fragment.
    ///
    /// `numreponse` is the shape of a link to a message whose page is not known (`page=1&numreponse=M`): the server ignores
    /// `page` then, so pass page 1. A public topic redirects to the page holding the message (`R25`); a private conversation
    /// (`cat=prive`) is served in place, that page at the requested URL (`R388a`, `R1315c`).
    public static func topicPage(
        topic: TopicID, page: Int = 1, anchor: Int? = nil, numreponse: Int? = nil
    ) throws(NetworkError) -> HTTPRequest {
        try requirePage(page)
        var query = [
            ("config", config), ("cat", topic.category.queryValue), ("post", String(topic.topic)), ("page", String(page))
        ]
        if let numreponse {
            guard numreponse >= 1 else { throw NetworkError.invalidRequest(reason: "numreponse must be 1 or more") }
            query.append(("numreponse", String(numreponse)))
        }
        var request = try HTTPRequest.get(url(path: "/forum2.php", query: query))
        if let anchor, let withFragment = URL(string: request.url.absoluteString + "#t\(anchor)") {
            request.url = withFragment
        }
        return request
    }

    /// R5 asked from a page of the same topic HFR already served (#1394): its canonical path with the page changed, one
    /// round trip instead of the one or two 301 hops `forum2.php` costs, each on a new connection. Legacy changed pages the
    /// same way (`TopicPageURLRouting.replacingPage`, `HFRswift/Swift/Common.swift:2818-2834` @ 87fe0d1c). HFR serves that
    /// path in place (`R298a`'s last hop), redirects a page past the end to the last one (`R24`'s 302) and an outdated slug
    /// to the current one (`R298e`).
    ///
    /// `served` counts only when it is a canonical page of this topic number on the forum origin (`https`, no port, no user
    /// info): any other URL, and a private conversation (served at `forum2.php` in place, `R388a`), gives the `forum2.php`
    /// request of `topicPage(topic:page:)`.
    public static func topicPage(topic: TopicID, page: Int, servedAt served: URL?) throws(NetworkError) -> HTTPRequest {
        try requirePage(page)
        guard topic.category != .privateMessages, let served, let stem = canonicalStem(of: served, topic: topic.topic) else {
            return try topicPage(topic: topic, page: page)
        }
        return try .get(url(path: "\(stem)_\(page).htm"))
    }

    /// The forum URL of a path a list row carries (`TopicSummary.lastPagePath`, relative), so it can be handed to
    /// `topicPage(topic:page:servedAt:)` as the page HFR serves (#1504). Nil for anything that is not a path on the forum
    /// origin; `servedAt` then still decides whether the URL is a canonical page of the topic.
    public static func forumURL(path: String) -> URL? {
        guard path.hasPrefix("/"), !path.hasPrefix("//") else { return nil }
        return URL(string: host + path)
    }

    /// The canonical page a list row carries, to hand to `topicPage(topic:page:servedAt:)` as the page HFR serves, so the first
    /// page read from that row is one request instead of `forum2.php` and its redirects (#865). Lists read logged out and
    /// search results give such a title link; logged-in and private message lists give `forum2.php` links (HFR-PROTOCOL §6c).
    ///
    /// Only for a row parsed from a page HFR served, never for a link a member wrote. Nil unless `row.path` is a canonical page
    /// of the row's own topic number (`row.topicID`) on the forum origin, without a query (so never a `numreponse` link). The
    /// category is not checked: the path and `row.topicID` are trusted to come from the same row.
    public static func servedPage(of row: TopicSummary) -> URL? {
        guard let topic = row.topicID, topic.category != .privateMessages, let url = forumURL(path: row.path),
              url.query() == nil, canonicalStem(of: url, topic: topic.topic) != nil
        else { return nil }
        return url
    }

    /// The path of `served` up to `sujet_<topic>`, when `served` is a canonical topic page of the forum origin
    /// (`/hfr/<forum>[/<sub-category>]/<slug>-sujet_<topic>_<page>.htm`, HFR-PROTOCOL R5), written as HFR serves it: the
    /// whole path, lower-case `sujet` and `.htm` as in every capture, the topic number as written, no `.` or `..` segment
    /// (encoded or not).
    static func canonicalStem(of served: URL, topic: Int) -> String? {
        guard ForumOrigin.isForumPage(served) else { return nil }
        let path = served.path(percentEncoded: true)
        let hasDotSegment = path.split(separator: "/").contains { segment in
            let decoded = String(segment).removingPercentEncoding ?? String(segment)
            return decoded == "." || decoded == ".."
        }
        guard !hasDotSegment, let parsed = CanonicalTopicPath(path: path), parsed.topic == topic else { return nil }
        return CanonicalTopicPath.stem(ofPath: path)
    }

    /// R5 for a known message: the page holding it, with its `#t<numreponse>` anchor.
    public static func topicPage(post: PostID, page: Int) throws(NetworkError) -> HTTPRequest {
        try topicPage(topic: post.topic, page: page, anchor: post.numreponse)
    }

    /// The quote view of one message (`quote_only=1`, #1039): the posts that quote message `numreponse` of `topic`, in place, with no
    /// pager (capture `R126a`, HFR-PROTOCOL §6c « Batch A »). Built in the exact shape of the capture, empty parameters
    /// included and in HFR's order, because that is the only shape seen; `subcategory` is the link's `subcat=` (HFR writes it empty
    /// for a forum without sub-categories).
    public static func quotingMessages(topic: TopicID, subcategory: Int?, numreponse: Int) throws(NetworkError) -> HTTPRequest {
        guard numreponse >= 1 else { throw NetworkError.invalidRequest(reason: "numreponse must be 1 or more") }
        let query = [
            ("config", config), ("cat", topic.category.queryValue), ("subcat", subcategory.map(String.init) ?? ""),
            ("post", String(topic.topic)), ("page", "1"), ("p", "1"), ("sondage", ""), ("owntopic", ""), ("trash", ""),
            ("trash_post", ""), ("print", ""), ("numreponse", String(numreponse)), ("quote_only", "1"), ("new", "0"), ("nojs", "0")
        ]
        return try HTTPRequest.get(url(path: "/forum2.php", query: query))
    }
}
