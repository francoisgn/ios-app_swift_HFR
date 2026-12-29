// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRNetwork
import HFRStorage
@testable import SwiftHFR
import Testing

/// LOT-159 D3 (#1297), the reader's author menu: the handlers `TopicReaderView` registers (`PseudoListActionHandler.all`) show
/// « Connecte-toi pour bloquer » while logged out, in place of Blacklist, and open the login.
@MainActor
struct SignInToBlockTests {
    private func registry(account: String?, opened: Counter) -> MessageActionRegistry {
        let store = PseudoListStore(persistence: InMemoryPseudoListPersistence())
        let handlers = PseudoListActionHandler.all(
            manager: PseudoListManager(store: store, account: account), confirm: { _ in }, rebuild: {},
            login: { opened.taps += 1 }
        )
        return MessageActionRegistry(handlers)
    }

    @MainActor final class Counter { var taps = 0 }

    private func context() -> MessageMenuContext {
        MessageMenuContext(numreponse: 5, author: "autre", actions: MessageActions())
    }

    @Test func loggedOutTheAuthorMenuHasTheSignInEntryAndNoBlocklist() async {
        let opened = Counter()
        let registry = registry(account: nil, opened: opened)
        let entries = registry.entries(for: context(), source: .avatar)
        #expect(entries == [.signInToBlock, .allowlist])
        #expect(entries.first?.title == "Connecte-toi pour bloquer")
        #expect(await registry.perform(.signInToBlock, with: context()))
        #expect(opened.taps == 1)
    }

    @Test func loggedInTheAuthorMenuIsUnchanged() async {
        let opened = Counter()
        let registry = registry(account: "moi", opened: opened)
        #expect(registry.entries(for: context(), source: .avatar) == [.blocklist, .allowlist])
        #expect(await !registry.perform(.signInToBlock, with: context()))
        #expect(opened.taps == 0)
    }

    // What the reader registers (`TopicReaderView` calls `pseudoListHandlers`): fails if it stops passing the sign-in handler or
    // does not reach the reader's login flag.
    @Test func theReaderRegistersTheSignInHandlerAndAsksItsViewForTheLogin() async {
        let store = PseudoListStore(persistence: InMemoryPseudoListPersistence())
        let reader = TopicReaderModel(target: ReaderTarget(source: .topic(readerTopic)), source: FakeTopicPages())
        let loggedOut = MessageActionRegistry(reader.pseudoListHandlers(
            lists: PseudoListManager(store: store, account: nil), confirm: { _ in }, rebuild: {}
        ))
        #expect(loggedOut.entries(for: context(), source: .avatar) == [.signInToBlock, .allowlist])
        #expect(!reader.asksLogin)
        #expect(await loggedOut.perform(.signInToBlock, with: context()))
        #expect(reader.asksLogin)
        let loggedIn = MessageActionRegistry(reader.pseudoListHandlers(
            lists: PseudoListManager(store: store, account: "moi"), confirm: { _ in }, rebuild: {}
        ))
        #expect(loggedIn.entries(for: context(), source: .avatar) == [.blocklist, .allowlist])
        #expect(TopicReaderModel(target: ReaderTarget(source: .topic(readerTopic)), source: FakeTopicPages())
            .pseudoListHandlers(lists: nil, confirm: { _ in }, rebuild: {}).isEmpty)
    }

    /// #1121: a real signed-out page, whose messages link to their author's profile (`R26`), with the live profile source, which
    /// refuses every profile signed out.
    private func tapAnAuthor(account: String?) async throws -> (reader: TopicReaderModel, flow: AuthorMenuFlow) {
        let page = try LiveTopicPageSourceTests.readerPage(of: "R26-topic-quotes-smileys-anon.html")
        let linked = try #require(page.messages.first { $0.actions.profileMemberID != nil && !$0.isContinuation })
        let reader = TopicReaderModel(target: ReaderTarget(source: .topic(readerTopic), page: 1), source: FakeTopicPages { _ in page })
        await reader.onAppear()
        let session = MockTransport(replies: [])
        let services = ReaderServices(
            imageFetcher: ReaderImageFetcher(transport: MockTransport(replies: [])),
            settings: ReaderSettings(
                autoLoadsThirdPartyImages: { false }, renderOptions: { ReaderRenderOptions() }, swipesPages: { false }
            ),
            profiles: LiveUserProfileSource(
                fetcher: PageFetcher(session: session, anonymous: session), isLoggedIn: { account != nil }
            ),
            pseudoLists: PseudoListManager(store: PseudoListStore(persistence: InMemoryPseudoListPersistence()), account: account)
        )
        if account == nil {
            let member = try #require(linked.actions.profileMemberID)
            await #expect(throws: ListLoadError.profileLoginRequired) { try await services.profiles.profile(memberID: member) }
        }
        let flow = AuthorMenuFlow()
        reader.install(MessageActionRegistry(reader.authorHandlers(
            flow: flow, services: services, composer: nil, confirm: { _ in }, rebuild: {}
        )))
        await reader.openMenu(post: linked.numreponse, source: .avatar, token: try #require(reader.document?.token))
        #expect(await session.requests.isEmpty)
        return (reader, flow)
    }

    @Test func aSignedOutTapOnAnAuthorOffersToSignInToBlock() async throws {
        let (reader, flow) = try await tapAnAuthor(account: nil)
        #expect(flow.profile == nil, "a profile the forum refuses signed out")
        let menu = try #require(reader.presentedMenu)
        #expect(menu.entries == [.signInToBlock, .allowlist])
        #expect(!reader.currentRenderOptions().authorsOpenProfiles, "VoiceOver hears a menu")
        await reader.perform(.signInToBlock, in: menu)
        #expect(reader.asksLogin)
    }

    @Test func aSignedInTapOnAnAuthorStillOpensTheProfile() async throws {
        let (reader, flow) = try await tapAnAuthor(account: "moi")
        #expect(reader.presentedMenu == nil)
        #expect(flow.profile != nil)
        #expect(reader.currentRenderOptions().authorsOpenProfiles)
    }

    @Test func theSignInEntryBelongsToTheAuthorMenuOnly() {
        let registry = registry(account: nil, opened: Counter())
        #expect(!registry.entries(for: context(), source: .message).contains(.signInToBlock))
        #expect(registry.offers(.avatar))
    }
}
