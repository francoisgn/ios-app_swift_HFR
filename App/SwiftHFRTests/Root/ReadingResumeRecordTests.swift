import HFRModels
import Observation
@testable import SwiftHFR
import Testing

/// LOT-145: what a window keeps while the member reads, moves and leaves.
@MainActor
struct ReadingResumeRecordTests: ReadingResumeTesting {
    /// The window writes what is kept when `record` changes: each move of the member has to be one that observation sees.
    @Test func everyMoveOfTheMemberIsSeen() async throws {
        let launched = launch(isSettled: true)
        let seen = ChangeCount()
        func expectSeen(_ what: String, _ move: () async throws -> Void) async rethrows {
            let before = seen.value
            withObservationTracking { _ = launched.resume.record } onChange: { MainActor.assumeIsolated { seen.value += 1 } }
            try await move()
            #expect(seen.value == before + 1, "\(what)")
        }
        let categories = launched.root.categories
        await expectSeen("a topic chosen") { categories.selectedTopic = resumeRow }
        let reader = try #require(launched.root.shownReader)
        await expectSeen("its page shown") { await reader.onAppear() }
        let token = try #require(reader.document?.token)
        await expectSeen("a scroll") { await reader.recordPosition(post: 101, token: token) }
        await expectSeen("another page") { await reader.goToPage(2) }
        await expectSeen("a row menu's page of the same topic") {
            categories.open(resumeRow, at: TopicOpening(target: ReaderTarget(source: .topic(readerTopic), page: 4)))
        }
        await expectSeen("another tab") { launched.root.selectedDestination = .tab(.messages) }
    }

    @Test func closingTheTopicForgetsIt() async throws {
        let launched = launch(isSettled: true)
        launched.root.categories.selectedTopic = resumeRow
        _ = try await load(launched)
        #expect(launched.resume.record != .reading(nil))
        launched.root.categories.selectedTopic = nil
        #expect(launched.resume.record == .reading(nil))
    }

    /// The tab on screen decides: a topic left open behind another tab is not what the member was reading.
    @Test func onlyTheTopicOnScreenIsKept() async throws {
        let launched = launch(isSettled: true)
        launched.root.categories.selectedTopic = resumeRow
        _ = try await load(launched)
        launched.root.selectedDestination = .tab(.favorites)
        #expect(launched.resume.record == .reading(nil))
    }

    @Test func aTopicOpenedFromBookmarksOrTheSearchIsKeptToo() async throws {
        let launched = launch(isSettled: true, initial: .plus(.bookmarks))
        launched.root.openInDetail(
            TopicReaderModel(target: ReaderTarget(source: .topic(readerTopic), page: 2), source: launched.pages), for: .bookmarks
        )
        _ = try await load(launched)
        #expect(launched.resume.record == .reading(try point(page: 2, message: nil)))
        launched.root.selectedDestination = .plus(.search)
        launched.root.search.selected = resumeRow
        _ = try await load(launched)
        #expect(launched.resume.record == .reading(try point(page: 1, message: nil)))
    }

    /// Two windows of one account: each keeps its own.
    @Test func twoWindowsKeepTheirOwnReading() async throws {
        let one = launch(isSettled: true)
        let two = launch(isSettled: true)
        one.root.categories.selectedTopic = resumeRow
        let reader = try await load(one)
        #expect(two.resume.record == .reading(nil))
        two.root.categories.selectedTopic = resumeRow
        let other = try await load(two)
        await other.goToPage(4)
        #expect(one.resume.record == .reading(try point(page: 1, message: nil)))
        #expect(two.resume.record == .reading(try point(page: 4, message: nil)))
        #expect(reader !== other)
    }
}

/// How many changes observation reported.
@MainActor
private final class ChangeCount {
    var value = 0
}
