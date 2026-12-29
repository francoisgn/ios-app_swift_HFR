// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRClient
import HFRNetwork
import HFRStorage
@testable import SwiftHFR
import SwiftUI
import Testing
import UIKit

/// #1120: Crédits opens the app's privacy policy (App Review guideline 5.1.1(i)) and support pages.
@MainActor
struct AppWebPageTests {
    private static let policy = "https://www.francois-g.com/hfr/confidentialite/"
    private static let support = "https://www.francois-g.com/hfr/assistance/"

    @Test func theTwoPagesAreTheListingsAddresses() {
        #expect(AppWebPage.allCases.map(\.title) == ["Politique de confidentialité", "Assistance"])
        #expect(AppWebPage.allCases.map(\.address) == [Self.policy, Self.support])
    }

    /// The listing holds the same two addresses: one that changes there changes here.
    @Test func theListingFileHoldsTheSameAddresses() throws {
        let file = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "docs/app-store/fiche.json")
        let listing = try String(contentsOf: file, encoding: .utf8)
        #expect(listing.contains("\"privacyPolicyUrl\": \"\(AppWebPage.privacyPolicy.address)\""))
        #expect(listing.contains("\"supportUrl\": \"\(AppWebPage.support.address)\""))
    }

    @Test(arguments: AppWebPage.allCases)
    func aPageFollowsTheBrowserSetting(page: AppWebPage) throws {
        let url = try #require(URL(string: page.address))
        #expect(page.action(defaultBrowser: false) == .inAppBrowser(url))
        #expect(page.action(defaultBrowser: true) == .defaultBrowser(url))
    }

    /// The real screen, signed out, as VoiceOver uses it: the two pages and the two contacts (#1128) are there under
    /// their titles, and activating one opens its address.
    /// « Navigateur par défaut » is on, so the address reaches `openURL` and nothing is requested.
    @Test(.timeLimit(.minutes(1)))
    func creditsOpensItsPagesAndContactsSignedOut() async throws {
        HostedAccessibility.beginAutomation()
        defer { HostedAccessibility.endAutomation() }
        let opened = OpenedURLs()
        let root = NavigationStack { AboutView(environment: Self.signedOut()) }
            .environment(\.openURL, OpenURLAction { url in
                opened.addresses.append(url.absoluteString)
                return .handled
            })
        let scene = try #require(UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 402, height: 1_200)
        window.rootViewController = UIHostingController(rootView: root)
        window.isHidden = false
        defer { window.isHidden = true }
        var rows: [(title: String, address: String)] = AppWebPage.allCases.map { ($0.title, $0.address) }
        rows += AboutContact.allCases.map { ($0.title, $0.address) }
        for title in rows.map({ $0.title }) {
            var row: NSObject?
            await until(every: .milliseconds(50)) {
                window.layoutIfNeeded()
                row = HostedAccessibility.elements(under: window).first {
                    $0.accessibilityLabel == title && $0.accessibilityTraits.contains(.button)
                }
                return row != nil
            }
            #expect(try #require(row, "no « \(title) » row in Crédits").accessibilityActivate())
        }
        #expect(opened.addresses == rows.map { $0.address })
    }

    private final class OpenedURLs { var addresses: [String] = [] }

    private static func signedOut() -> AppEnvironment {
        var settings = ReaderSettings(
            autoLoadsThirdPartyImages: { false }, renderOptions: { ReaderRenderOptions() }, swipesPages: { false }
        )
        settings.opensLinksInDefaultBrowser = { true }
        return AppEnvironment(
            session: HFRSession(), dataSource: FakeDataSource(), visibility: ForumVisibility(), currentAccountName: nil,
            topicPages: FakeTopicPages(),
            reader: ReaderServices(
                imageFetcher: ReaderImageFetcher(transport: MockTransport(replies: [])), settings: settings, profiles: FakeUserProfiles([])
            ),
            privateMessages: FakePrivateMessages(), composer: nil, filteredPosts: .unavailable,
            favoriteStores: FavoritesStores(
                layout: FavoritesLayoutStore(persistence: InMemorySmallStorePersistence()),
                superFavorites: SuperFavoritesStore(persistence: InMemorySmallStorePersistence()), account: nil
            ),
            flagActions: nil, memberAvatars: nil,
            pseudoListsSnapshot: PseudoListsSnapshot(store: PseudoListStore(persistence: InMemoryPseudoListPersistence()), account: nil),
            blocklistChanges: nil, privateMessageCount: nil
        )
    }
}
