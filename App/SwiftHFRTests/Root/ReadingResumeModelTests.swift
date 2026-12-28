// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRStorage
@testable import SwiftHFR
import Testing

/// LOT-145: the topic a window was showing when iOS ended the app comes back, for the same owner only, and never in the way of
/// anything else. Two launches of one window: what the first keeps is handed to the second, as the scene's storage does.
@MainActor
struct ReadingResumeModelTests: ReadingResumeTesting {
    // MARK: The way back

    @Test func theTopicItsPageAndTheMessageComeBackAtTheNextLaunch() async throws {
        let first = launch()
        first.resume.windowDidBecomeActive(saved: nil, notificationIsPending: false)
        first.root.categories.selectedTopic = resumeRow
        let read = try await load(first)
        await read.goToPage(3)
        await read.recordPosition(post: 301, token: try #require(read.document?.token))
        guard case .reading(let kept?) = first.resume.record else {
            Issue.record("nothing kept: \(first.resume.record)")
            return
        }
        #expect(kept == (try point()))

        let second = launch(initial: .tab(.messages))
        second.resume.windowDidBecomeActive(saved: kept.encoded(), notificationIsPending: false)
        #expect(second.root.selectedDestination == .tab(.favorites))
        #expect(second.resume.step == .loading)
        let back = try await load(second)
        #expect(back.page?.currentPage == 3)
        #expect(back.document?.anchor == 301)
        // One request, for that page: the restoration adds nothing to what opening a topic asks HFR.
        #expect(second.pages.requests == [ReaderTarget(source: .topic(readerTopic), page: 3)])
        // Kept again at once, before any scroll.
        #expect(second.resume.record == .reading(kept))
        #expect(second.resume.notice.text == nil)
    }

    /// A message deleted since: the first one after it, else the page's top.
    @Test(arguments: [(299, 300), (300, 300), (301, 301), (999, nil)] as [(Int, Int?)])
    func aMessageThatIsGoneLandsOnTheNextOne(message: Int, landing: Int?) async throws {
        let second = launch()
        second.resume.windowDidBecomeActive(saved: try point(message: message).encoded(), notificationIsPending: false)
        let reader = try await load(second)
        #expect(reader.document?.anchor == landing)
        #expect(second.resume.step == .idle)
        #expect(second.root.shownReader === reader)
    }

    /// Before the window is active nothing is opened and what is saved is left alone: iOS may build the root in the background.
    @Test func aWindowThatWasNeverActiveLeavesTheSavedReadingAlone() {
        let launched = launch()
        #expect(launched.resume.record == .untouched)
        #expect(launched.pages.requests.isEmpty)
        #expect(launched.root.selectedDestination == .tab(.categories))
    }

    /// While its page loads the topic is not kept: one that ends the app is not tried again at every launch.
    @Test func aTopicStillLoadingIsNotKept() throws {
        let launched = launch()
        launched.resume.windowDidBecomeActive(saved: try point().encoded(), notificationIsPending: false)
        #expect(launched.resume.step == .loading)
        #expect(launched.resume.record == .reading(nil))
    }

    // MARK: Whose reading

    @Test func anotherOwnersReadingStaysAway() throws {
        let saved = try point().encoded()
        for other in ["someone else", nil] as [String?] {
            let launched = launch(owner: other)
            launched.resume.windowDidBecomeActive(saved: saved, notificationIsPending: false)
            #expect(launched.resume.step == .idle)
            #expect(launched.root.shownReader == nil)
            #expect(launched.root.selectedDestination == .tab(.categories))
            // Another account's: dropped. No owner (the accounts cannot be read): left alone.
            #expect(launched.resume.stored(replacing: saved, isInBackground: false) == (other == nil ? saved : nil))
        }
    }

    /// The root rebuilt by a sign-in, a sign-out or another account opens nothing, and drops what the window kept.
    @Test func aRootRebuiltInAWindowAlreadyShownBringsNothingBack() throws {
        let launched = launch(isSettled: true)
        #expect(launched.resume.record == .reading(nil))
        launched.resume.windowDidBecomeActive(saved: try point().encoded(), notificationIsPending: false)
        #expect(launched.root.shownReader == nil)
    }

    /// The Keychain cannot be read at launch, then « Réessayer » works: the first root has no owner, the second one brings back.
    @Test func aRootWithoutAnOwnerLeavesTheReadingToTheNextOne() throws {
        let saved = try point().encoded()
        let locked = launch(owner: nil)
        locked.resume.windowDidBecomeActive(saved: saved, notificationIsPending: false)
        locked.resume.notificationWillOpen()
        #expect(!locked.resume.isSettled)
        let kept = locked.resume.stored(replacing: saved, isInBackground: false)
        #expect(kept == saved)

        let readable = launch(isSettled: locked.resume.isSettled)
        readable.resume.windowDidBecomeActive(saved: kept, notificationIsPending: false)
        #expect(readable.resume.isSettled)
        #expect(readable.resume.step == .loading)
    }

    @Test(arguments: [Data?.none, Data(), Data("{\"owner\":".utf8)])
    func unreadableDataIsANormalStart(saved: Data?) {
        let launched = launch()
        launched.resume.windowDidBecomeActive(saved: saved, notificationIsPending: false)
        #expect(launched.root.selectedDestination == .tab(.categories))
        #expect(launched.resume.step == .idle)
        #expect(launched.resume.notice.text == nil)
    }

    // MARK: A notification wins

    @Test func aNotificationWaitingKeepsTheReadingAway() throws {
        let launched = launch()
        launched.resume.windowDidBecomeActive(saved: try point().encoded(), notificationIsPending: true)
        #expect(launched.root.shownReader == nil)
        #expect(launched.root.selectedDestination == .tab(.categories))
    }

    /// The other order: the root took the notification before the saved reading was looked at.
    @Test func aNotificationAlreadyTakenKeepsTheReadingAway() throws {
        let launched = launch()
        launched.resume.notificationWillOpen()
        launched.resume.windowDidBecomeActive(saved: try point().encoded(), notificationIsPending: false)
        #expect(launched.root.shownReader == nil)
    }

    @Test func aNotificationThatComesLaterReplacesATopicStillLoading() throws {
        let launched = launch(initial: .tab(.favorites))
        launched.resume.windowDidBecomeActive(saved: try point().encoded(), notificationIsPending: false)
        launched.resume.notificationWillOpen()
        #expect(launched.root.favorites.selectedTopic == nil)
        #expect(launched.resume.notice.text == nil)
    }

    @Test func aNotificationThatComesOnceTheTopicIsShownLeavesItInItsTab() async throws {
        let launched = launch()
        launched.resume.windowDidBecomeActive(saved: try point().encoded(), notificationIsPending: false)
        let reader = try await load(launched)
        launched.resume.notificationWillOpen()
        #expect(launched.root.favorites.shownReader === reader)
    }

    // MARK: A topic that does not load

    @Test(arguments: [ListLoadError.server(status: 404), .server(status: 410), .notAuthenticated("login"), .unreadable])
    func aTopicThatIsGoneLeavesTheStartScreenWithAMessage(error: ListLoadError) async throws {
        let pages = FakeTopicPages { (_) async throws(ListLoadError) -> ReaderPage in throw error }
        let launched = launch(pages: pages)
        launched.resume.windowDidBecomeActive(saved: try point().encoded(), notificationIsPending: false)
        _ = try await load(launched)
        #expect(launched.root.selectedDestination == .tab(.categories))
        #expect(launched.root.favorites.selectedTopic == nil)
        #expect(launched.resume.notice.text == ReadingResumeModel.goneText)
        #expect(launched.resume.step == .idle)
        // Nothing is kept: the next launch starts normally.
        #expect(launched.resume.record == .reading(nil))
        launched.resume.clearNotice()
        #expect(launched.resume.notice.text == nil)
    }

    /// HFR's notice page (no message on it) is no topic page either.
    @Test func aNoticeInsteadOfTheTopicIsGoneToo() async throws {
        let pages = FakeTopicPages { target in
            ReaderPage(topicID: nil, title: "", currentPage: target.page, maxPage: 1, messages: [], notice: "notice")
        }
        let launched = launch(pages: pages)
        launched.resume.windowDidBecomeActive(saved: try point().encoded(), notificationIsPending: false)
        _ = try await load(launched)
        #expect(launched.root.selectedDestination == .tab(.categories))
        #expect(launched.resume.notice.text == ReadingResumeModel.goneText)
    }

    /// No connection says nothing about the topic: its reader stays with « Réessayer », and the next launch tries again.
    @Test(arguments: [ListLoadError.offline, .timedOut, .server(status: 503), .maintenance("m"), .other])
    func aTopicThatCannotLoadForNowIsKept(error: ListLoadError) async throws {
        let pages = FakeTopicPages { (_) async throws(ListLoadError) -> ReaderPage in throw error }
        let launched = launch(pages: pages)
        let saved = try point()
        launched.resume.windowDidBecomeActive(saved: saved.encoded(), notificationIsPending: false)
        let reader = try await load(launched)
        #expect(launched.resume.step == .failedForNow)
        #expect(launched.root.shownReader === reader)
        #expect(launched.resume.notice.text == nil)
        #expect(launched.resume.record == .reading(saved))

        pages.handler = { target in readerPage(page: target.page) }
        await reader.retry()
        #expect(launched.resume.step == .shown)
        #expect(reader.document?.anchor == 301)
        #expect(launched.resume.record == .reading(saved))
    }

    /// Going back to the list from that failure closes the topic for good.
    @Test func leavingATopicThatCannotLoadForgetsIt() async throws {
        let pages = FakeTopicPages { (_) async throws(ListLoadError) -> ReaderPage in throw .offline }
        let launched = launch(pages: pages)
        launched.resume.windowDidBecomeActive(saved: try point().encoded(), notificationIsPending: false)
        _ = try await load(launched)
        launched.root.favorites.resumedTopicDidClose()
        launched.resume.stepDidChange()
        #expect(launched.resume.step == .idle)
        #expect(launched.resume.record == .reading(nil))
        #expect(launched.root.selectedDestination == .tab(.favorites))
    }

    /// The member went to another tab while the topic loaded: its failure does not take them away from it.
    @Test func aLateFailureLeavesTheMemberWhereTheyWent() async throws {
        let pages = FakeTopicPages { (_) async throws(ListLoadError) -> ReaderPage in throw .server(status: 404) }
        let launched = launch(pages: pages)
        launched.resume.windowDidBecomeActive(saved: try point().encoded(), notificationIsPending: false)
        let reader = try #require(launched.root.shownReader)
        launched.root.selectedDestination = .tab(.messages)
        await reader.onAppear()
        launched.resume.stepDidChange()
        #expect(launched.root.selectedDestination == .tab(.messages))
        #expect(launched.root.favorites.selectedTopic == nil)
    }

    // MARK: The selection of a topic brought back

    @Test func aRowTappedLaterIsNoLongerTheTopicBroughtBack() throws {
        let launched = launch()
        launched.resume.windowDidBecomeActive(saved: try point().encoded(), notificationIsPending: false)
        let favorites = launched.root.favorites
        #expect(favorites.resumedTopicID == favorites.selectedTopic?.id)
        #expect(favorites.resumedTopicID != nil)
        let row = TopicSummary(topicID: TopicID(category: .forum(13), topic: 7), title: "Autre", path: "/x")
        favorites.selectedTopic = row
        #expect(favorites.resumedTopicID == nil)
        // The column going back to the list then leaves the row's selection to the list.
        favorites.resumedTopicDidClose()
        #expect(favorites.selectedTopic == row)
    }
}
