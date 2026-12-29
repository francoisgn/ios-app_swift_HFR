// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRNetwork
import HFRParsing

/// A topic list page with the URL HFR served it from (after redirects).
struct ServedTopicList: Sendable {
    let page: TopicListPage
    let servedAt: URL?
}

extension ServedTopicList: AnnouncesPrivateMessages {
    var announcedUnreadPrivateMessages: Int? { page.unreadPrivateMessages }
}

/// What the navigation screens need from the forum: fetch and parse, nothing else.
protocol ForumDataSource: Sendable {
    /// The home page: categories, login state, unread private messages.
    func forumList() async throws(ListLoadError) -> ForumListPage
    /// One page of a forum's topic list, filtered by `filter` (`owntopic`); `subcategory` narrows it to one sub-forum (`subcat`).
    func topicList(
        category: CategoryID, subcategory: Int?, filter: TopicListFilter, page: Int
    ) async throws(ListLoadError) -> TopicListPage
    /// One page of a category's unfiltered list, asked at its canonical path when `servedAt` is the URL a page of that list
    /// was served from (#773); the answer says where it was served, for the next page.
    func categoryList(_ category: CategoryID, page: Int, servedAt: URL?) async throws(ListLoadError) -> ServedTopicList
    /// One page of a forum opened from its forum-relative path (`/hfr/<cat>/<sub>/liste_sujet-1.htm`).
    func topicList(path: String, page: Int) async throws(ListLoadError) -> TopicListPage
    /// The favourites page for `filter` (`.favorites` or `.flagged`).
    func favorites(filter: TopicListFilter) async throws(ListLoadError) -> FavoritesPage
}

/// The live data source: `PageFetcher` (LOT-045) then the list parsers (LOT-021, 022, 024).
///
/// Lists are fetched with the account's session (flags need it); no topic page is fetched here, so nothing is marked read.
struct LiveForumDataSource: ForumDataSource {
    let fetcher: PageFetcher
    /// The account's session, for pages the fetcher has no endpoint for (a sub-forum link).
    let transport: any HTTPTransport

    func forumList() async throws(ListLoadError) -> ForumListPage {
        let raw = try await fetch { () async throws(NetworkError) -> RawPage in try await fetcher.home() }
        do throws(ListPageFailure) {
            return try ForumListParser.parse(raw.text)
        } catch {
            throw ListLoadError(error)
        }
    }

    func topicList(
        category: CategoryID, subcategory: Int?, filter: TopicListFilter, page: Int
    ) async throws(ListLoadError) -> TopicListPage {
        let raw = try await fetch { () async throws(NetworkError) -> RawPage in
            try await fetcher.topicList(category: category, subcategory: subcategory, filter: filter, page: page)
        }
        do throws(ListPageFailure) {
            return try TopicListParser.parse(raw.text, pageURL: raw.finalURL.absoluteString)
        } catch {
            throw ListLoadError(error)
        }
    }

    func categoryList(_ category: CategoryID, page: Int, servedAt: URL?) async throws(ListLoadError) -> ServedTopicList {
        let raw = try await fetch { () async throws(NetworkError) -> RawPage in
            try await fetcher.topicList(category: category, page: page, servedAt: servedAt)
        }
        do throws(ListPageFailure) {
            let list = try TopicListParser.parse(raw.text, pageURL: raw.finalURL.absoluteString)
            return ServedTopicList(page: list, servedAt: raw.finalURL)
        } catch {
            throw ListLoadError(error)
        }
    }

    func topicList(path: String, page: Int) async throws(ListLoadError) -> TopicListPage {
        // HFR pages a forum through `liste_sujet-<n>.htm` (HFR-PROTOCOL §7b B2); the link comes from the home page, so it is
        // a forum path, never a URL of another host.
        guard let pagePath = SubforumPath.page(page, of: path), let url = HFREndpoint.absoluteURL(href: pagePath) else {
            throw .other
        }
        let raw = try await fetch { () async throws(NetworkError) -> RawPage in
            if Task.isCancelled { throw .cancelled }
            return RawPage(response: try await transport.send(.get(url)))
        }
        do throws(ListPageFailure) {
            return try TopicListParser.parse(raw.text, pageURL: raw.finalURL.absoluteString)
        } catch {
            throw ListLoadError(error)
        }
    }

    func favorites(filter: TopicListFilter) async throws(ListLoadError) -> FavoritesPage {
        let raw = try await fetch { () async throws(NetworkError) -> RawPage in try await fetcher.favorites(filter: filter) }
        do throws(ListPageFailure) {
            return try FavoritesParser.parse(raw.text)
        } catch {
            throw ListLoadError(error)
        }
    }

    private func fetch(_ request: () async throws(NetworkError) -> RawPage) async throws(ListLoadError) -> RawPage {
        do throws(NetworkError) {
            return try await request()
        } catch {
            throw ListLoadError(error)
        }
    }
}
