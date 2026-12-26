import Testing
import UIKit

/// On iOS 26.5 one layout pass of a split view can keep the main thread busy for minutes on a loaded machine, then end by itself: the
/// system's own, with no view of the app in it (#1191). A test that waits for a state then sees its deadline pass before the state got a
/// turn. So a wait does not count such a time, and prints it with the test's name (« [main thread stall] » in the log): it fails
/// nothing by itself, and is not hidden either.
struct StallAwareDeadline {
    /// More than this between two looks at the condition is a stall; the waits look every 20 to 50 ms.
    static let stall = Duration.seconds(5)

    private(set) var end: ContinuousClock.Instant
    private var lastLook: ContinuousClock.Instant

    init(timeout: Duration, from now: ContinuousClock.Instant = .now) {
        end = now + timeout
        lastLook = now
    }

    /// Whether the wait is over, asked after each look at the condition. Several stalls in one test can still reach the 10 minutes of a
    /// test (ci.yml), which then fails by name.
    mutating func hasPassed(at now: ContinuousClock.Instant = .now, report: (Duration) -> Void = StallAwareDeadline.report) -> Bool {
        let away = now - lastLook
        lastLook = now
        if away > Self.stall {
            end += away
            report(away)
        }
        return now > end
    }

    static func report(_ away: Duration) {
        let seconds = away.formatted(.units(allowed: [.seconds], width: .narrow))
        print("[main thread stall] \(Test.current?.name ?? "no test"): \(seconds) (#1191)")
    }
}

/// Lays `window` out, and prints a pass that took longer than a stall: for the first layout of a hosted root, which no wait covers.
@MainActor
func layOut(_ window: UIWindow) {
    let took = ContinuousClock().measure { window.layoutIfNeeded() }
    if took > StallAwareDeadline.stall { StallAwareDeadline.report(took) }
}

struct StallAwareDeadlineTests {
    private let start = ContinuousClock.Instant.now

    @Test func aWaitEndsAtItsDeadlineWhenTheMainThreadAnswers() {
        var deadline = StallAwareDeadline(timeout: .seconds(8), from: start)
        var reported: [Duration] = []
        #expect(!deadline.hasPassed(at: start + .seconds(4)) { reported.append($0) })
        #expect(!deadline.hasPassed(at: start + .seconds(8)) { reported.append($0) })
        #expect(deadline.hasPassed(at: start + .seconds(9)) { reported.append($0) })
        #expect(reported.isEmpty)
    }

    @Test func aStallIsReportedAndNotCounted() {
        var deadline = StallAwareDeadline(timeout: .seconds(8), from: start)
        var reported: [Duration] = []
        // 34 s in one pass, as in CI job 160514148687: what the wait is for still gets its 8 s.
        #expect(!deadline.hasPassed(at: start + .seconds(34)) { reported.append($0) })
        #expect(!deadline.hasPassed(at: start + .seconds(38)) { reported.append($0) })
        #expect(deadline.hasPassed(at: start + .seconds(43)) { reported.append($0) })
        #expect(reported == [.seconds(34)])
    }
}
