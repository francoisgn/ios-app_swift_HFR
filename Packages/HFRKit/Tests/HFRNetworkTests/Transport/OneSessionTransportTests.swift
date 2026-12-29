// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import HFRModels
import Testing
@testable import HFRNetwork

/// #811: reads and writes share one `URLSession`, and a write still never follows a redirect. Real sockets on 127.0.0.1.
struct OneSessionTransportTests {
    /// Ephemeral configuration ignoring proxy environment variables: the target is 127.0.0.1.
    private static func proxylessConfiguration() -> URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.connectionProxyDictionary = [:]
        return configuration
    }

    private static func write(to url: URL, limit: Int? = nil, timeout: Double = RequestTimeout.standard) -> HTTPRequest {
        var request = HTTPRequest.post(
            url, form: FormBody([("content", "x")]), timeout: timeout, redirectPolicy: .doNotFollow
        )
        request.maximumBodyBytes = limit
        return request
    }

    /// The account session's own delegate would follow each of these redirects (they stay on the allowed host), so only the
    /// write's refusal can stop them: read whole or as a stream (`limit`), and 307 and 308 would replay the POST with its body.
    @Test(arguments: [301, 302, 303, 307, 308], [nil, 10_000] as [Int?])
    func aWriteNeverFollowsARedirectItsSessionWouldFollow(status: Int, limit: Int?) async throws {
        let server = try LoopbackServer { request in
            switch request.path {
            case "/write":
                ServerReply(status: status, headers: ["Location": "/landed", "Set-Cookie": "sid=fake; Path=/"])
            case "/read": ServerReply(status: 302, headers: ["Location": "/landed-read"])
            default: ServerReply()
            }
        }
        defer { server.stop() }
        let session = HFRSession(
            cookies: [StoredCookie(name: "md_user", value: "fakepseudo", domain: "127.0.0.1", path: "/")], hashCheck: nil,
            now: Date(), configuration: Self.proxylessConfiguration(), hosts: .exactHost("127.0.0.1")
        )

        let written = try await session.send(Self.write(to: server.baseURL.appending(path: "write"), limit: limit))
        #expect(written.statusCode == status)
        #expect(written.url.path == "/write")
        #expect(written.redirectLocation?.path == "/landed")
        #expect(server.requests.map(\.path) == ["/write"])
        #expect(server.requests.first?.headers["cookie"] == "md_user=fakepseudo")
        #expect(await session.cookies().contains { $0.name == "sid" && $0.value == "fake" })

        // The refusal belongs to the write alone: a read sent after it on the same session is still followed.
        var read = HTTPRequest.get(server.baseURL.appending(path: "read"))
        read.maximumBodyBytes = limit
        #expect(try await session.send(read).url.path == "/landed-read")
        #expect(server.requests.map(\.path) == ["/write", "/read", "/landed-read"])
    }

    // swift-corelibs-foundation opens a session per request for its idle limit, so only Apple platforms can show the next two.
    #if !canImport(FoundationNetworking)
    /// A write in flight is a task of the session the transport was given, whole or streamed (`limit`).
    @Test(.timeLimit(.minutes(3)), arguments: [nil, 10_000] as [Int?])
    func aWriteIsATaskOfTheSessionOfTheReads(limit: Int?) async throws {
        let server = try LoopbackServer { ServerReply(hangs: $0.method == "POST") }
        defer { server.stop() }
        let session = URLSession(configuration: Self.proxylessConfiguration())
        defer { session.invalidateAndCancel() }
        let transport = URLSessionTransport(session: session)
        _ = try await transport.send(.get(server.baseURL))

        let request = Self.write(to: server.baseURL, limit: limit, timeout: 600)
        let write = Task { try await transport.send(request) }
        while !server.requests.contains(where: { $0.method == "POST" }) { try await Task.sleep(for: .milliseconds(20)) }
        let methods = await session.allTasks.compactMap { $0.originalRequest?.httpMethod }
        #expect(methods.contains("POST"))
        write.cancel()
        _ = await write.result
    }

    /// With a server that keeps connections open, a write leaves on the connection of a followed read. Two sessions never share
    /// one, however many pairs are sent; ten pairs, because a connection may return to the pool just after the read's answer.
    @Test(.timeLimit(.minutes(3))) func aWriteReusesTheConnectionOfARead() async throws {
        let server = try LoopbackServer { _ in ServerReply(keepsAlive: true) }
        defer { server.stop() }
        let session = URLSession(configuration: Self.proxylessConfiguration())
        defer { session.invalidateAndCancel() }
        let transport = URLSessionTransport(session: session)
        var shared = false
        for _ in 0..<10 where !shared {
            _ = try await transport.send(.get(server.baseURL))
            _ = try await transport.send(Self.write(to: server.baseURL))
            let reads = Set(server.requests.filter { $0.method == "GET" }.map(\.connection))
            let writes = Set(server.requests.filter { $0.method == "POST" }.map(\.connection))
            shared = !reads.isDisjoint(with: writes)
        }
        #expect(shared)
    }
    #endif
}
