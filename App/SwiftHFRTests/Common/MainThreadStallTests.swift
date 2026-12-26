import Foundation
import Testing

/// Both `until` helpers through a real stall of the main thread, short: 0.3 s is one here, 1 s is all that a wait forgives.
@MainActor
@Suite(.serialized)
struct MainThreadStallTests: ReaderWebTesting {
    enum Helper: CaseIterable { case shared, web }

    final class Told: @unchecked Sendable {
        private let lock = NSLock()
        private var lines: [String] = []
        private var failures: [String] = []
        func line(_ text: String) { lock.withLock { lines.append(text) } }
        func failure(_ text: String) { lock.withLock { failures.append(text) } }
        var all: (lines: [String], failures: [String]) { lock.withLock { (lines, failures) } }
    }

    private func rule(_ told: Told, late: Duration = .seconds(60)) -> MainThreadStalls {
        MainThreadStalls(
            limit: .milliseconds(300), forgiven: .seconds(1), late: late, report: { told.line($0) }, fail: { told.failure($0) }
        )
    }

    /// Waits 0.2 s for the look number `held`; the first `stalls` looks keep the main thread for 0.5 s each.
    private func wait(_ helper: Helper, held: Int, stalls: Int) async -> Bool {
        var looks = 0
        let condition = {
            looks += 1
            if looks <= stalls { Thread.sleep(forTimeInterval: 0.5) }
            return looks >= held
        }
        return switch helper {
        case .shared: await SwiftHFRTests.until(timeout: .milliseconds(200), condition)
        case .web: await until(condition, timeout: .milliseconds(200))
        }
    }

    @Test(arguments: Helper.allCases) func aStallIsForgivenAndToldWhenTheTestAsks(helper: Helper) async {
        let told = Told()
        let held = await MainThreadStalls.$rule.withValue(rule(told)) { await wait(helper, held: 3, stalls: 1) }
        #expect(held)
        #expect(told.all.lines == ["[main thread stall] aStallIsForgivenAndToldWhenTheTestAsks(helper:): 0s"])
        #expect(told.all.failures.isEmpty)
    }

    /// `until` reads its condition once more at the deadline, hence the fourth look.
    @Test(arguments: Helper.allCases) func aStallCountsWhenTheTestDoesNotAsk(helper: Helper) async {
        #expect(MainThreadStalls.rule == nil)
        #expect(await !wait(helper, held: 4, stalls: 1))
    }

    @Test(arguments: Helper.allCases) func aWaitForgivesOnlySoMuch(helper: Helper) async {
        let told = Told()
        let held = await MainThreadStalls.$rule.withValue(rule(told)) { await wait(helper, held: 20, stalls: 20) }
        #expect(!held)
        #expect(told.all.failures.first?.hasPrefix("main thread stalled for 1s in one wait, more than the 1s it forgives") == true)
    }

    @Test(arguments: Helper.allCases) func aStateThatNeverComesStillEndsTheWait(helper: Helper) async {
        let told = Told()
        let held = await MainThreadStalls.$rule.withValue(rule(told)) { await wait(helper, held: .max, stalls: 1) }
        #expect(!held)
        #expect(told.all.lines.count == 1 && told.all.failures.isEmpty)
    }

    @Test(arguments: Helper.allCases) func aStallOfTheLastLookAndALateWaitAreTold(helper: Helper) async {
        let told = Told()
        let held = await MainThreadStalls.$rule.withValue(rule(told, late: .milliseconds(100))) { await wait(helper, held: 1, stalls: 1) }
        #expect(held)
        #expect(told.all.lines.map { $0.prefix(while: { $0 != "]" }) } == ["[main thread stall", "[late wait"])
    }

    @Test(.forgivesMainThreadStalls) func theTraitSetsTheRuleOfItsTest() {
        #expect(MainThreadStalls.rule?.forgiven == .seconds(240))
    }
}
