// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
// UI and logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn

import Foundation
import HFRModels
import HFRNetwork
import HFRParsing

/// Which topic page the reader shows, and the message to scroll to.
struct ReaderTarget: Hashable, Sendable {
    /// How the page is requested.
    enum Source: Hashable, Sendable {
        /// A topic by category and number, the only topic source since LOT-137. It is asked for through `forum2.php` (HFR
        /// redirects it to the canonical page), or at the canonical path of `servedPage` when there is one. A link is read by
        /// LOT-095's router, which knows its category, and is never fetched as written.
        case topic(TopicID)
        /// The quote view of one message (`quote_only=1`, #1039): the posts that quote it, in place, without a pager. Asked for as
        /// capture `R126a` shows it, rebuilt from the link's values, never fetched as the link wrote it.
        case quotingMessages(HFRQuotingLink)
    }

    var source: Source
    /// Page to show, 1-based.
    var page: Int
    /// Message number to scroll to once the page is shown (the `#t<numreponse>` anchor), nil for the top.
    var anchor: Int?
    /// The message of a `numreponse=M` link (bookmarks, AQ, permalinks): HFR picks the page that holds it, so the link's
    /// `page=` is not that page and `page` is only a placeholder (issue #106). A public topic redirects to that page (`R25`);
    /// a private conversation is served in place, and its page is read from the pager (`R1315c`).
    var numreponse: Int?
    /// A canonical URL HFR gave for a page of this topic: the one it served the shown page at (`ReaderPage.pageURL`, #1394), or
    /// the one a list row carries (`HFREndpoint.servedPage(of:)`, #865). A page is asked for at its canonical path rather than
    /// through `forum2.php` and its redirects (the engine checks it, `HFREndpoint.topicPage(topic:page:servedAt:)`).
    /// Only a served page or a served list row sets it, never a link a member wrote.
    var servedPage: URL?

    /// Creates a target; pages below 1 become 1.
    init(source: Source, page: Int = 1, anchor: Int? = nil, numreponse: Int? = nil, servedPage: URL? = nil) {
        self.source = source
        self.page = max(1, page)
        self.anchor = anchor
        self.numreponse = numreponse
        self.servedPage = servedPage
    }

    /// The page a topic row opens: the flag link (last read position, with its anchor) when the row has one, else the
    /// row's own link (`TopicOpenPolicy.defaultDecision`, legacy `HFRswift/Swift/Common.swift:2593-2635` on `master`).
    /// Favourites rows already hold their resume link in `path` (LOT-024). A row carrying its canonical path asks for the page
    /// there (#865), unless its link names a message.
    init?(opening topic: TopicSummary) {
        let link = topic.flagPath ?? topic.path
        if let target = ReaderTarget(link: link, fallbackTopic: topic.topicID) {
            self = target
        } else if let topicID = topic.topicID {
            self.init(source: .topic(topicID), page: topic.currentPage ?? 1)
        } else {
            return nil
        }
        if numreponse == nil { servedPage = HFREndpoint.servedPage(of: topic) }
    }

    /// The target of a forum link, nil when the link is not a topic or private message page of the forum. LOT-095's router
    /// is the only link parser (LOT-137): page and anchor are kept, so a post link opens its page at the post (issue #106),
    /// and a link naming a message lets HFR pick its page (R25). `fallbackTopic` is the topic the caller already knows (a
    /// list row): a canonical path of that same topic number opens it even when its forum segment is not in the catalogue
    /// (#125), because the request is then built from the known topic, never from the link.
    init?(link: String, fallbackTopic: TopicID? = nil) {
        guard let url = Self.forumURL(link) else { return nil }
        switch HFRLinkRoute.route(for: url) {
        case .topic(let routed), .privateMessageThread(let routed):
            self.init(routed)
        default:
            // The path alone is read: a `-sujet_N_P.htm` in the query or fragment never names a page.
            guard let fallbackTopic, let canonical = HFRURL.canonicalTopicPath(in: url.path(percentEncoded: true)),
                  canonical.topic == fallbackTopic.topic
            else { return nil }
            self.init(source: .topic(fallbackTopic), page: canonical.page, anchor: HFRURL.anchorPostNumber(in: url.absoluteString))
        }
    }

    /// The target of a routed topic link: its page, or, when it names a message, no page (HFR serves the message's page).
    init(_ link: HFRTopicLink) {
        if let message = link.numreponse {
            self.init(source: .topic(link.id), anchor: link.scrollTarget, numreponse: message)
        } else {
            self.init(source: .topic(link.id), page: link.page ?? 1, anchor: link.anchorPostNumber)
        }
    }

    /// The same topic at another page, anchor dropped; the served page is kept, so the page is one request (#1394).
    func atPage(_ page: Int) -> ReaderTarget {
        ReaderTarget(source: source, page: page, servedPage: servedPage)
    }

    /// `link` as an `https` URL of the forum host on the default port; nil for anything else (another host, an explicit
    /// port, user info). Links the reader fetches with the session must stay on the forum origin (LESSONS 37, 43).
    static func forumURL(_ link: String) -> URL? {
        guard let resolved = HFRURL.absolute(link), resolved.host() == HFRURL.forumHost,
              var components = URLComponents(url: resolved, resolvingAgainstBaseURL: false),
              components.port == nil else { return nil }
        components.scheme = "https"
        return components.url
    }
}
