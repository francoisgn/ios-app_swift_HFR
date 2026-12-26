import Testing
import UIKit

/// On iOS 26.5 one layout pass of a split view can keep the main thread busy for minutes on a loaded machine, then end by itself: the
/// system's own, a split view with no code of the app does it (#1191). A wait then runs out before the state it waits for got a turn.
///
/// A suite or a test that shows a split view asks for `.forgivesMainThreadStalls`; its waits (`until`, `ReaderWebTesting.until`) then
/// leave such a time out of their limit, up to `forgiven` in one wait: beyond, the wait fails and names the stall. Each stall is
/// printed with the test's name; CI turns the lines into warnings and counts them (`scripts/app_test_shards.py stalls`). Everywhere
/// else a wait counts every second. `scripts/tests/test_app_test_shards.py` holds the list of who asks for it.
struct MainThreadStalls: SuiteTrait, TestTrait, TestScoping {
    /// The rule of the running test; nil when it did not ask for one.
    @TaskLocal static var rule: MainThreadStalls?

    /// More than this between two looks at a condition is a stall; the waits look every 20 to 50 ms.
    var limit = Duration.seconds(5)
    /// The longest pass seen took 233 s. One wait that uses it all still leaves the test inside its 10 minutes (ci.yml).
    var forgiven = Duration.seconds(240)
    /// A wait that took longer than this says so, whatever it waited for.
    var late = Duration.seconds(10)
    var report: @Sendable (String) -> Void = { print($0) }
    var fail: @Sendable (String) -> Void = { Issue.record(Comment(rawValue: $0)) }

    /// A suite's tests get it too.
    var isRecursive: Bool { true }

    func provideScope(for test: Test, testCase: Test.Case?, performing function: @Sendable () async throws -> Void) async throws {
        try await Self.$rule.withValue(self) { try await function() }
    }

    static func line(_ kind: String, _ text: String) -> String { "[\(kind)] \(Test.current?.name ?? "no test"): \(text)" }
}

extension Trait where Self == MainThreadStalls {
    static var forgivesMainThreadStalls: Self { MainThreadStalls() }
}

/// The deadline of one wait, asked after each look at its condition.
struct WaitDeadline {
    private let rule = MainThreadStalls.rule
    private let start: ContinuousClock.Instant
    private var end: ContinuousClock.Instant
    private var lastLook: ContinuousClock.Instant
    private var stalled = Duration.zero

    init(timeout: Duration, from now: ContinuousClock.Instant = .now) {
        start = now
        end = now + timeout
        lastLook = now
    }

    /// Whether the wait is over.
    mutating func hasPassed(at now: ContinuousClock.Instant = .now) -> Bool {
        look(at: now)
        return now > end
    }

    /// The condition held: a stall during that last look, and a long wait, are told too.
    mutating func conditionHeld(at now: ContinuousClock.Instant = .now) {
        look(at: now)
        guard let rule, now - start > rule.late else { return }
        rule.report(MainThreadStalls.line("late wait", "\((now - start).inSeconds), \(stalled.inSeconds) of it stalled"))
    }

    private mutating func look(at now: ContinuousClock.Instant) {
        let away = now - lastLook
        lastLook = now
        guard let rule, away > rule.limit else { return }
        rule.report(MainThreadStalls.line("main thread stall", away.inSeconds))
        end += max(.zero, min(away, rule.forgiven - stalled))
        stalled += away
        if stalled > rule.forgiven {
            let allowed = rule.forgiven.inSeconds
            rule.fail("main thread stalled for \(stalled.inSeconds) in one wait, more than the \(allowed) it forgives (#1191)")
        }
    }
}

extension Duration {
    /// Whole seconds, the same in every language: a script reads them.
    var inSeconds: String { "\(components.seconds)s" }
}

/// Lays `window` out and prints a pass as long as a stall: the first layout of a hosted root, which no wait covers.
@MainActor
func layOut(_ window: UIWindow) {
    let took = ContinuousClock().measure { window.layoutIfNeeded() }
    guard let rule = MainThreadStalls.rule, took > rule.limit else { return }
    rule.report(MainThreadStalls.line("main thread stall", took.inSeconds))
}
