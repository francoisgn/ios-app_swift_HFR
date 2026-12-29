// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRNetwork
import Testing
@testable import HFRClient

/// #500: the account's posts per page, read from the profile edit page 3 in a probe session.
@Suite("Posts per page flow (#500)")
struct PostsPerPageFlowTests {
    private static let pageURL = URL(string: "https://forum.hardware.fr/user/editprofil.php?config=hfr.inc&page=3")
        ?? URL(fileURLWithPath: "/")
    private static let expiry = Date().addingTimeInterval(86_400)

    private static func cookie(_ name: String, _ value: String) -> StoredCookie {
        StoredCookie(name: name, value: value, domain: ".hardware.fr", path: "/", expiresDate: expiry)
    }

    private static func account() -> HFRSession {
        HFRSession(cookies: [cookie("md_user", "user2"), cookie("md_passs", "fakepass"), cookie("md_id", "900002")])
    }

    private static func page3(topicpp value: String? = nil) throws -> HTTPResponse {
        var html = try Capture.page("R55-p3-profile-edit-page3")
        if let value {
            // No capture holds a set value: only the attribute of the captured input changes.
            html = html.replacingOccurrences(of: "name=\"topicpp\" value=\"\"", with: "name=\"topicpp\" value=\"\(value)\"")
        }
        return HTTPResponse(
            statusCode: 200,
            headers: ["Content-Type": "text/html; charset=utf-8", "Set-Cookie": "md_passs=again; path=/; domain=.hardware.fr"],
            url: pageURL,
            body: Data(html.utf8)
        )
    }

    private static func flow(
        _ replies: [Result<HTTPResponse, NetworkError>], account: HFRSession = account()
    ) -> (PostsPerPageFlow, MockTransport) {
        let probe = MockTransport(replies: replies)
        return (PostsPerPageFlow(session: account, makeProbe: { _ in probe }), probe)
    }

    @Test("R55-p3: one GET of page 3 that follows no redirect; an unset value gives nil")
    func readsUnset() async throws {
        let account = Self.account()
        let before = await account.cookies()
        let (flow, probe) = Self.flow([.success(try Self.page3())], account: account)
        #expect(try await flow.load() == nil)
        #expect(PostsPerPageFlow.whenUnknown == 40)
        let requests = await probe.requests
        #expect(requests.map(\.url) == [Self.pageURL])
        #expect(requests.first?.method == .get)
        #expect(requests.first?.redirectPolicy == .doNotFollow)
        #expect(await account.cookies() == before)
        #expect(await account.hashCheck == nil)
    }

    @Test("A set value is returned")
    func readsValue() async throws {
        let (flow, _) = Self.flow([.success(try Self.page3(topicpp: "20"))])
        #expect(try await flow.load() == 20)
    }

    @Test("HFR's stale-session page (`R70c`) is `sessionExpired`, and the account keeps its cookies")
    func staleSession() async throws {
        let account = Self.account()
        let before = await account.cookies()
        let stale = try Capture.response("R70c-profile-edit-page1-stale-session", url: Self.pageURL)
        let (flow, _) = Self.flow([.success(stale)], account: account)
        await #expect(throws: AccountPollError.sessionExpired(.credentialsRefused)) { try await flow.load() }
        #expect(await account.cookies() == before)
    }

    @Test("A login adopted while the stale page was in flight: no verdict, no value, and the error says why")
    func sessionChangedMeanwhile() async throws {
        let account = Self.account()
        let stale = try Capture.response("R70c-profile-edit-page1-stale-session", url: Self.pageURL)
        let login = [Self.cookie("md_user", "user2"), Self.cookie("md_passs", "loginpass"), Self.cookie("md_id", "900002")]
        let transport = MockTransport { _ async throws(NetworkError) -> HTTPResponse in
            try? await account.adoptLogin(cookies: login, hashCheck: "newhash", now: Date())
            return stale
        }
        let flow = PostsPerPageFlow(session: account, makeProbe: { _ in transport })
        await #expect(
            throws: AccountPollError.page(.malformed("the session changed while the display settings page was read"))
        ) { try await flow.load() }
        #expect(await account.cookies().first { $0.name == "md_passs" }?.value == "loginpass")
    }

    @Test("A redirect is not the page")
    func redirect() async throws {
        let moved = HTTPResponse(statusCode: 302, headers: ["Location": "/"], url: Self.pageURL, body: Data())
        let (flow, probe) = Self.flow([.success(moved)])
        await #expect(throws: AccountPollError.self) { try await flow.load() }
        #expect(await probe.requests.count == 1)
    }

    @Test("A page served from another URL is refused, whatever it holds")
    func elsewhere() async throws {
        let page = try Self.page3(topicpp: "20")
        let moved = HTTPResponse(statusCode: 200, headers: page.headers, url: Capture.profilePage1, body: page.body)
        let (flow, _) = Self.flow([.success(moved)])
        await #expect(
            throws: AccountPollError.page(.malformed("the display settings page was not served in place (status 200)"))
        ) { try await flow.load() }
    }

    @Test("A logged-out answer (`R71b`) is a page error, and a network failure stays one")
    func failures() async throws {
        let loggedOut = try Capture.response("R71b-profile-edit-page1-anon", url: Self.pageURL)
        let (other, _) = Self.flow([.success(loggedOut)])
        await #expect(throws: AccountPollError.page(.malformed("no posts per page on the display settings page"))) {
            try await other.load()
        }
        let (offline, _) = Self.flow([.failure(.timedOut)])
        await #expect(throws: AccountPollError.network(.timedOut)) { try await offline.load() }
    }

    @Test("A cancelled task sends nothing")
    func cancelled() async throws {
        let (flow, probe) = Self.flow([.success(try Self.page3())])
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await flow.load()
        }
        await #expect(throws: AccountPollError.network(.cancelled)) { try await task.value }
        #expect(await probe.requests.isEmpty)
    }
}
