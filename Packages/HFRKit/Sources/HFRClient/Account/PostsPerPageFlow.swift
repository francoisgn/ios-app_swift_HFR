// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRNetwork
import HFRParsing

/// Reads the account's posts per page (`topicpp`, HFR-PROTOCOL §7 "Posts per page"): one read-only GET of the profile
/// edit page 3 (`R55-p3`), for page counts computed outside a topic page (`RESTFlagBucketClient`, #500).
///
/// The request runs in an `AccountProbe`: an ephemeral session seeded with the account's cookies, so the cookies HFR sets
/// again on this page are written back nowhere, and the account session is only read, apart from the confirmed check that
/// HFR's stale-session page drops (#1424). It follows no redirect, is never retried and never writes the profile.
///
/// The value belongs to the account: a caller holds it per account, never under another one.
public struct PostsPerPageFlow: Sendable {
    /// The page size a caller uses when `load` gives none: 40, the anonymous size (`R04`, E19) and what the one captured
    /// account with an unset value is served (user2: `R55-p3`, `R21`).
    public static let whenUnknown = RESTDocument.postsPerPage

    private let probes: AccountProbe.Source

    /// Creates a flow that reads with the cookies of `session`, without ever changing it.
    public init(session: HFRSession) {
        self.probes = AccountProbe.Source(account: session, makeProbe: nil)
    }

    /// Creates a flow with another probe factory (tests).
    init(session: HFRSession, makeProbe: @escaping @Sendable ([StoredCookie]) -> any HTTPTransport) {
        self.probes = AccountProbe.Source(account: session, makeProbe: makeProbe)
    }

    /// The account's posts per page, nil when the page does not tell it (`ProfileEditPageParser.postsPerPage`): the
    /// caller then uses `whenUnknown`.
    /// - Throws: `network`; `page` for a logged-out, redirected or other page, and for a stale-session page that answers
    ///   cookies replaced meanwhile (a login adopted in flight: load again); `sessionExpired` when HFR answers that page to
    ///   the account's current cookies.
    public func load() async throws(AccountPollError) -> Int? {
        let answer: AccountProbe.Answer
        do throws(NetworkError) {
            var request = try HFREndpoint.editProfile(page: .display)
            // A redirect is not the page: refuse it below instead of sending the cookies on to wherever it leads.
            request.redirectPolicy = .doNotFollow
            answer = try await probes.open().read(request)
        } catch {
            throw .network(error)
        }
        if let reason = answer.expiry { throw .sessionExpired(reason) }
        // A stale page without a verdict answers cookies the account no longer holds. Not nil: that would read as unset.
        if answer.staleSession != nil {
            throw .page(.malformed("the session changed while the display settings page was read"))
        }
        guard answer.isServedInPlace else {
            throw .page(.malformed("the display settings page was not served in place (status \(answer.page.statusCode))"))
        }
        do {
            return try ProfileEditPageParser.postsPerPage(answer.page.text)
        } catch {
            throw .page(.malformed("no posts per page on the display settings page"))
        }
    }
}
