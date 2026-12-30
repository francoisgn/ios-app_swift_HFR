// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRNetwork
import HFRParsing

/// An account session for page reads: every answer is returned unchanged, and one that says the session is gone closes the
/// session's 60 s confirmed-check window (`SessionRefreshFlow.checkBeforeWrite`, #820), so the next gated write asks HFR.
///
/// Give it to whatever reads the forum with the account's cookies: `PageFetcher(session: AccountPageTransport(session:))`,
/// a form, a search. Not to a probe (`AccountProbe` compares the cookies it sent before it gives a verdict on the account)
/// nor to a cookie-less request: neither answer is about the account session. A write reads its answer with
/// `WriteAnswer.read`, which applies the same rule.
///
/// The answer describes the cookies the request carried: a login adopted meanwhile may lose a fresh check to it, which costs
/// one more check and is never unsafe.
public struct AccountPageTransport: HTTPTransport {
    private let session: any PostingSession

    /// Reads pages through `session`.
    public init(session: HFRSession) {
        self.session = session
    }

    /// Same, through any session (tests: a scripted one).
    init(through session: any PostingSession) {
        self.session = session
    }

    /// Performs the exchange in the session; the answer or the failure is the session's own.
    public func perform(_ request: HTTPRequest) async throws(NetworkError) -> HTTPResponse {
        let response = try await session.perform(request)
        if LoggedOutAnswer.matches(response) { await session.clearConfirmedCheck() }
        return response
    }
}

/// HFR's own word, in an answer to a request an account session sent, that this session is gone (#820).
///
/// It decides only whether the confirmed check is dropped, never what a flow reports: a page taken for one by mistake costs
/// one more check, so an ambiguous one counts.
enum LoggedOutAnswer {
    /// How HFR writes the message block of every captured page that holds one.
    private static let messageBlock = Data("class=\"hop\"".utf8)
    /// Up to this size a page is parsed whatever its markup, so the verdict is the parsers' and not `messageBlock`'s: the
    /// largest captured message page is 3 351 bytes (`W11x`).
    static let alwaysParsedSize = 16 * 1024

    /// True for a 2xx that is:
    /// - the stale-session page (`R70a`–`R70d`), whatever was asked;
    /// - HFR's sentence for a missing session (`W17c`, `R89`, `W47`);
    /// - a message instead of the private message list or of a private thread, which the list parsers report as
    ///   `.notAuthenticated`. `R121a` is the list without cookies; no capture shows it to a session that still holds
    ///   `md_user`. The threads that match are all ambiguous, and count: another account's (`R96b`), a deleted one (`R96c`,
    ///   `R96d`, `RA5`, `R130d`), one the member was removed from (`R131`).
    static func matches(_ response: HTTPResponse) -> Bool {
        guard (200..<300).contains(response.statusCode), mayHoldMessage(response.body) else { return false }
        let html = response.decodedText().text
        return isStaleSession(html, url: response.url) || isLoggedOutSentence(html, url: response.url)
            || isPrivateWall(html, url: response.url)
    }

    /// False for an ordinary list or topic page, which is then neither decoded nor parsed: every page read comes here.
    private static func mayHoldMessage(_ body: Data) -> Bool {
        body.count <= alwaysParsedSize || body.range(of: messageBlock) != nil
    }

    private static func isStaleSession(_ html: String, url: URL) -> Bool {
        (try? StaleSessionNoticeParser.isStaleSessionNotice(html: html, requestURL: url)) == true
    }

    /// `.alertPrepare` knows both of HFR's sentences; the other contexts know the first one only.
    private static func isLoggedOutSentence(_ html: String, url: URL) -> Bool {
        (try? HopResponseParser.classify(html: html, context: .alertPrepare, requestURL: url))?.kind == .loggedOut
    }

    /// Lists and threads only: a composer's message (`R440a` on `message.php`) says nothing of the session.
    private static func isPrivateWall(_ html: String, url: URL) -> Bool {
        guard ForumOrigin.isForumPage(url), ["/forum1.php", "/forum2.php"].contains(url.path()) else { return false }
        do throws(ListPageFailure) {
            _ = try TopicListParser.parse(html, pageURL: url.absoluteString)
            return false
        } catch {
            if case .notAuthenticated = error { return true }
            return false
        }
    }
}
