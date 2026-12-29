// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import HFRModels
@testable import HFRNetwork
import HFRParsing
import Testing
@testable import HFRClient

/// #820: whatever page the account session reads, an answer that says the session is gone closes the confirmed-check
/// window of the gated writes. Every answer is a capture; the session is scripted, or answered
/// in the process and limited to the loopback host, so no request can reach HFR.
@Suite("Page reads of the account session close the confirmed-check window (#820)")
struct AccountPageTransportTests {
    private static let list = "https://forum.hardware.fr/forum1.php?config=hfr.inc&cat=13&page=1"
    private static let messages = "https://forum.hardware.fr/forum1.php?config=hfr.inc&cat=prive&page=1"
    private static let thread = "https://forum.hardware.fr/forum2.php?config=hfr.inc&cat=prive&post=1&page=1"
    private static let composer = "https://forum.hardware.fr/message.php?config=hfr.inc&cat=prive&post=1"
    private static let favorites = "https://forum.hardware.fr/forum1f.php?owntopic=1"

    private static func url(_ raw: String) throws -> URL { try #require(URL(string: raw)) }

    /// Reads `file` served at `raw` with `status`; how many times the session's check was dropped.
    private static func drops(_ file: String, at raw: String, status: Int = 200) async throws -> Int {
        let reply = try Capture.response(file, url: url(raw), status: status)
        let session = ScriptedPostingSession([.success(reply)])
        let answer = try await AccountPageTransport(through: session).perform(.get(url(raw)))
        #expect(answer == reply)
        #expect(await session.requests.count == 1)
        return await session.clearedChecks
    }

    @Test("The stale-session page drops the check whatever page was asked", arguments: [
        ("R70a-home-stale-session", "https://forum.hardware.fr/"), ("R70b-favourites-owntopic1-stale-session", favorites),
        ("R70b-favourites-owntopic1-stale-session", list), ("R70b-favourites-owntopic1-stale-session", messages),
        ("R70b-favourites-owntopic1-stale-session", thread)
    ])
    func stalePage(file: String, page: String) async throws {
        #expect(try await Self.drops(file, at: page) == 1)
    }

    @Test("A page the list parsers report as not authenticated drops the check", arguments: [
        ("R121a-mp-list-logged-out", messages), ("R96b-mpstorage-thread-other-account-not-addressed", thread),
        ("RA5-mp-thread-after-delete-owner", thread), ("R131-mp-thread-removed-member-not-addressed", thread)
    ])
    func notAuthenticated(file: String, page: String) async throws {
        #expect(throws: ListPageFailure.self) { try TopicListParser.parse(Capture.page(file), pageURL: page) }
        #expect(try await Self.drops(file, at: page) == 1)
    }

    @Test("HFR's sentences for a missing session drop the check", arguments: [
        "W17c-mp-reply-logged-out-rejected", "R89-modo-alert-page-logged-out", "W47-modo-alert-logged-out-rejected"
    ])
    func sentences(file: String) async throws {
        #expect(try await Self.drops(file, at: Self.composer) == 1)
    }

    /// No capture is written so; the parsers read the class whatever its quotes, and the drop must follow them.
    @Test("A message block in another markup than the captures' drops the check too", arguments: [
        ("W17c-mp-reply-logged-out-rejected", composer, "class='hop'"), ("R89-modo-alert-page-logged-out", list, "class = \"hop\""),
        ("R70a-home-stale-session", list, "class='hop'"), ("R121a-mp-list-logged-out", messages, "class=\"hop erreur\"")
    ])
    func otherMarkup(file: String, page: String, block: String) throws {
        let html = try Capture.page(file).replacing("class=\"hop\"", with: block)
        #expect(!html.contains("class=\"hop\"") && html.contains(block))
        #expect(LoggedOutAnswer.matches(HTTPResponse(statusCode: 200, url: try Self.url(page), body: Data(html.utf8))))
    }

    @Test("A page too long to be always parsed is still read when it holds the message block")
    func longPage() throws {
        let padding = "<!--" + String(repeating: "x", count: LoggedOutAnswer.alwaysParsedSize) + "-->"
        let html = try Capture.page("W17c-mp-reply-logged-out-rejected") + padding
        #expect(LoggedOutAnswer.matches(HTTPResponse(statusCode: 200, url: try Self.url(Self.composer), body: Data(html.utf8))))
    }

    @Test("An ordinary page, an empty list, another refusal or a redirect keeps the check", arguments: [
        ("R02-home-logged-in-unread-mp", "https://forum.hardware.fr/", 200), ("R21-topic-p1-logged-in", list, 200),
        ("R95j-mp-list-owner-after-thread-delete", messages, 200), ("R08-1-list-cat13-owntopic1-empty", list, 200),
        ("R529a-member-only-category-list-anon", list, 200), ("RA5-mp-thread-after-delete-owner", composer, 200),
        ("W20a-mp-reply-flood", composer, 200), ("R70a-home-stale-session", list, 302), ("R70a-home-stale-session", list, 500)
    ])
    func otherPages(file: String, page: String, status: Int) async throws {
        #expect(try await Self.drops(file, at: page, status: status) == 0)
    }

    @Test("A failed exchange keeps the check: it says nothing of the session")
    func failure() async throws {
        let session = ScriptedPostingSession([.failure(.timedOut)])
        await #expect(throws: NetworkError.timedOut) {
            try await AccountPageTransport(through: session).perform(.get(Self.url(Self.list)))
        }
        #expect(await session.clearedChecks == 0)
    }

    /// The app's composition: the fetcher's session is watched, its cookie-less transport is not.
    @Test("A page fetcher drops the check on a logged-out list of the account, never on an anonymous one")
    func pageFetcher() async throws {
        let wall = try Capture.response("R121a-mp-list-logged-out", url: Self.url(Self.messages))
        let session = ScriptedPostingSession([.success(wall)])
        let fetcher = PageFetcher(
            session: AccountPageTransport(through: session), anonymous: MockTransport(replies: [.success(wall)])
        )
        _ = try await fetcher.privateMessages(page: 1, as: .anonymous)
        #expect(await session.clearedChecks == 0)
        _ = try await fetcher.privateMessages(page: 1)
        #expect(await session.clearedChecks == 1)
    }

    /// The storage flows read the MP list themselves (LOT-052).
    @Test("The MPStorage search drops the check when the MP list says the session is gone")
    func storageSearch() async throws {
        let wall = try Capture.response("R121a-mp-list-logged-out", url: Self.url(Self.messages))
        let session = ScriptedPostingSession([.success(wall)])
        await #expect(throws: MPStorageTransportError.self) { try await MPStorageTransport().findThread(through: session) }
        #expect(await session.clearedChecks == 1)
    }

    // MARK: - The real session

    /// A real account session, answered in the process by `CannedProtocol` and limited to the loopback host.
    private static func realAccount(_ fixture: WindowFixture) -> HFRSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [CannedProtocol.self]
        return HFRSession(
            cookies: fixture.identity("user2"), hashCheck: "fake-token", now: fixture.start, configuration: configuration,
            hosts: .exactHost("127.0.0.1")
        )
    }

    @Test("The app's reads close the window of the session itself: the next gated write asks HFR again; an ordinary page does not",
          arguments: [("W17c-mp-reply-logged-out-rejected", 2), ("R21-topic-p1-logged-in", 1)])
    func realSession(file: String, checks: Int) async throws {
        let fixture = WindowFixture()
        let factory = ProbeFactory(try fixture.step())
        let flow = fixture.refresh(factory)
        let session = Self.realAccount(fixture)
        #expect(try await flow.checkBeforeWrite(session) == .valid)
        let url = try Self.url("http://127.0.0.1/\(file)")
        let answer = try await AccountPageTransport(session: session).perform(.get(url))
        #expect(answer.decodedText().text == (try Capture.page(file)))
        fixture.clock.advance(by: 1)
        #expect(try await flow.checkBeforeWrite(session) == .valid)
        #expect(factory.probes.count == checks)
    }

    @Test("A probe of the account never closes the account's window")
    func probe() async throws {
        let fixture = WindowFixture()
        let session = Self.realAccount(fixture)
        #expect(try await fixture.refresh(ProbeFactory(try fixture.step())).checkBeforeWrite(session) == .valid)
        let probe = session.probe(cookies: fixture.identity("user2"), now: fixture.start)
        _ = try await AccountPageTransport(session: probe).perform(.get(Self.url("http://127.0.0.1/W17c-mp-reply-logged-out-rejected")))
        #expect(await session.confirmedCheck != nil)
    }
}

/// Answers every request with the capture its path names, so a real `HFRSession` reads a page without a network.
private final class CannedProtocol: URLProtocol, @unchecked Sendable {
    override static func canInit(with request: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url, let page = try? Capture.page(url.lastPathComponent),
              let response = HTTPURLResponse(
                  url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "text/html; charset=utf-8"]
              )
        else {
            client?.urlProtocol(self, didFailWithError: URLError(.fileDoesNotExist))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(page.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
