import Foundation
import HFRModels
import Synchronization
import Testing
@testable import HFRClient
@testable import HFRNetwork

/// #1066: at most 2 AQ writes in any 60 s, one short of the AQ service's anti-flood ban (HFR-PROTOCOL §8).
@Suite("AQ write limit")
struct AQWriteLimitTests {
    /// A clock the test moves by hand.
    final class Clock: Sendable {
        private let instant = Mutex(Date(timeIntervalSince1970: 1_800_000_000))
        var now: Date { instant.withLock { $0 } }
        func advance(_ seconds: Double) { instant.withLock { $0 += seconds } }
    }

    @Test("the server's ban needs 3 AQs in 60 s: the client stops at 2")
    func limitStaysUnderTheBan() {
        #expect(AQWriteLimit.maximumWrites == 2)
        #expect(AQWriteLimit.window == 60)
    }

    @Test("two writes pass, the third within the window is refused with the wait until the oldest leaves it")
    func thirdWriteInTheWindowIsRefused() {
        let clock = Clock()
        let limit = AQWriteLimit { clock.now }
        #expect(limit.reserve() == nil)
        clock.advance(10)
        #expect(limit.reserve() == nil)
        clock.advance(20)
        #expect(limit.reserve() == 30)
    }

    @Test("a refused write is not counted: the next one is allowed as soon as the oldest leaves the window")
    func refusalIsNotCounted() {
        let clock = Clock()
        let limit = AQWriteLimit { clock.now }
        #expect(limit.reserve() == nil)
        clock.advance(10)
        #expect(limit.reserve() == nil)
        clock.advance(49.999)
        #expect(limit.reserve() != nil)
        clock.advance(0.001)
        // The first write is a whole window behind: one more passes, the second write still counts.
        #expect(limit.reserve() == nil)
        #expect(limit.reserve() == 10)
    }

    @Test("a clock set back keeps the earlier writes counted")
    func clockSetBackKeepsWrites() {
        let clock = Clock()
        let limit = AQWriteLimit { clock.now }
        #expect(limit.reserve() == nil)
        #expect(limit.reserve() == nil)
        clock.advance(-3600)
        #expect(limit.reserve() != nil)
    }

    @Test("create over the limit throws tooSoon and sends nothing; creations and additions share the limit")
    func createOverTheLimitSendsNothing() async throws {
        let clock = Clock()
        let body = try AQClientTests.capture("T50-aq-create-answer.txt")
        let transport = MockTransport { request async throws(NetworkError) -> HTTPResponse in
            HTTPResponse(statusCode: 200, headers: ["Content-Type": "text/plain;charset=UTF-8"], url: request.url, body: body)
        }
        let client = AQClient(
            configuration: try AQConfiguration(baseURL: AQClientTests.base), transport: transport,
            writeLimit: AQWriteLimit { clock.now }
        )
        try await client.create(AQCreateTests.report())
        try await client.create(AQCreateTests.report(existingAlertID: 7))
        clock.advance(15)
        await #expect(throws: AQCreateError.tooSoon(retryAfter: 45)) {
            try await client.create(AQCreateTests.report())
        }
        #expect(await transport.requests.count == 2)
    }

    @Test("an unconfirmed write counts: it may have been recorded")
    func unconfirmedWriteCounts() async throws {
        let clock = Clock()
        let transport = MockTransport { request async throws(NetworkError) -> HTTPResponse in
            HTTPResponse(statusCode: 200, headers: [:], url: request.url, body: Data())
        }
        let client = AQClient(
            configuration: try AQConfiguration(baseURL: AQClientTests.base), transport: transport,
            writeLimit: AQWriteLimit { clock.now }
        )
        for _ in 0..<2 {
            await #expect(throws: AQCreateError.unconfirmed(.unrecognizedAnswer(statusCode: 200, code: nil))) {
                try await client.create(AQCreateTests.report())
            }
        }
        await #expect(throws: AQCreateError.tooSoon(retryAfter: 60)) {
            try await client.create(AQCreateTests.report())
        }
        #expect(await transport.requests.count == 2)
    }

    @Test("an invalid report is refused before the limit and does not count")
    func invalidReportDoesNotCount() async throws {
        let (client, transport) = try AQCreateTests.created()
        for _ in 0..<3 {
            await #expect(throws: AQCreateError.invalidReport(.missing(.title))) {
                try await client.create(AQCreateTests.report(title: " "))
            }
        }
        try await client.create(AQCreateTests.report())
        try await client.create(AQCreateTests.report())
        #expect(await transport.requests.count == 2)
    }

    @Test("every client shares the device's limit by default")
    func clientsShareTheDeviceLimit() throws {
        let client = AQClient(configuration: try AQConfiguration(baseURL: AQClientTests.base))
        #expect(client.writeLimit === AQWriteLimit.shared)
    }
}
