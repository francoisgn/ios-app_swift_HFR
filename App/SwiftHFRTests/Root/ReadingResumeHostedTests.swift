// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRModels
import HFRNetwork
import HFRStorage
@testable import SwiftHFR
import SwiftUI
import Testing
import UIKit

/// LOT-145: on a phone the Favoris split is collapsed, and no row is tapped for a topic a relaunch brings back: the tab itself has to
/// push the reader, else the topic never loads. The reader loads its page only once its screen appears.
@MainActor
@Suite(.serialized, .enabled { await TestDevice.isPhone })
struct ReadingResumeHostedTests: ReaderWebTesting {
    private func favorites(pages: FakeTopicPages) -> NavigationModel {
        let data = FakeDataSource()
        data.favoritesHandler = { _ in FavoritesPage(sections: [favoriteSection(13, (1...3).map { favoriteTopic($0) })]) }
        return NavigationModel(dataSource: data, topicPages: pages, startupSource: .favorites, favorites: favoritesOptions())
    }

    private func host(_ navigation: NavigationModel) throws -> UIWindow {
        let reader = ReaderServices(
            imageFetcher: ReaderImageFetcher(transport: MockTransport(replies: [])),
            settings: ReaderSettings(
                autoLoadsThirdPartyImages: { false }, renderOptions: { ReaderRenderOptions() }, swipesPages: { false }
            ),
            profiles: FakeUserProfiles([]), offline: nil
        )
        let scene = try #require(UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        window.rootViewController = UIHostingController(rootView: TabView(selection: .constant(0)) {
            Tab("Favoris", systemImage: "star", value: 0) {
                FavoritesTabView(navigation: navigation, reader: reader, composer: nil)
            }
        }
        .environment(makeModel(store: InMemoryCredentialStore())))
        window.isHidden = false
        return window
    }

    private func settle(_ window: UIWindow, until condition: () -> Bool) async -> Bool {
        await until({
            window.layoutIfNeeded()
            return condition()
        }, timeout: .seconds(60))
    }

    /// Favoris is the start tab (built before the topic comes back), or another tab is (built after).
    @Test(arguments: [false, true])
    func theReaderIsPushedAndLoads(tabIsBuiltAfter: Bool) async throws {
        let pages = FakeTopicPages()
        let navigation = favorites(pages: pages)
        let place = ReadingPlace(topic: readerTopic, page: 3, message: 301)
        if tabIsBuiltAfter { _ = navigation.resume(place) }
        let window = try host(navigation)
        defer { window.isHidden = true }
        if !tabIsBuiltAfter {
            #expect(await settle(window) { navigation.topicList(for: .favorites).loader.value != nil })
            _ = navigation.resume(place)
        }
        let reader = try #require(navigation.shownReader)
        #expect(await settle(window) { reader.page != nil }, "the reader never appeared")
        #expect(pages.requests == [ReaderTarget(source: .topic(readerTopic), page: 3)])
        // The list under it left the topic, which none of its rows is, selected.
        #expect(navigation.shownReader === reader)
    }
}
