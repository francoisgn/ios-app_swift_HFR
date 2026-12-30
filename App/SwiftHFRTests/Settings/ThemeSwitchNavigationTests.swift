// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRModels
import HFRStorage
@testable import SwiftHFR
import SwiftUI
import Testing
import UIKit

/// #1673: a change made on Réglages › Thème keeps the user there. A change between the Legacy theme (gone since #1026) and a gallery
/// theme changed the structure of `appScreenBackground()` around the Plus tab's root, so the stack dropped what it had pushed:
/// Réglages and Thème.
@MainActor
@Suite(.serialized)
struct ThemeSwitchNavigationTests {
    /// Where Réglages sits, as the app builds it.
    enum Layout: CaseIterable {
        /// The Plus tab's stack (`RootTabsView`): Réglages pushed by `navigationDestination(item:)` over the Plus list.
        case plusTab
        /// The sidebar's two-column split (`RootSidebarView`), collapsed in a compact width: Réglages at the root of the detail stack.
        case sidebar
        /// The same split in a regular width, both columns shown.
        case wideSidebar
        /// Réglages at the root of a stack.
        case stackRoot

        /// The window's width: compact, or a regular width for the wide sidebar.
        var width: CGFloat { self == .wideSidebar ? 1100 : 402 }
    }

    private struct Host: View {
        let theme: ThemeSettingsModel
        let layout: Layout
        @State private var entry: PlusEntry? = .settings

        var body: some View {
            Group {
                switch layout {
                case .plusTab:
                    ThemedNavigationStack {
                        List { Text("Plus") }
                            .listLook()
                            .navigationTitle("Plus")
                            .navigationDestination(item: $entry) { _ in settings.appScreenBackground() }
                    }
                case .sidebar, .wideSidebar:
                    NavigationSplitView(preferredCompactColumn: .constant(.detail)) {
                        List { Text("Plus") }.listLook().navigationTitle("Plus").appScreenBackground()
                    } detail: {
                        ThemedNavigationStack { settings }
                    }
                case .stackRoot:
                    ThemedNavigationStack { settings }
                }
            }
            .appTheme(theme)
            .environment(GeneralSettingsModel(store: InMemorySettingsStore()))
            .environment(OptionalFeatureSettings(store: InMemorySettingsStore()))
            .environment(SeasonalThemeModel(store: InMemorySettingsStore()))
            .environment(AccountsModel.preview())
            .environment(AppLockModel.preview())
        }

        private var settings: some View {
            SettingsView(store: InMemorySettingsStore(), notifications: MPNotificationSettingsModel(
                store: InMemorySettingsStore(), ledger: NotificationLedgerStore(persistence: InMemorySmallStorePersistence()),
                reschedule: {}, permission: FakeNotificationPermission(.allowed)
            ))
        }
    }

    /// The navigation controllers below `controller`, deepest last.
    private func stacks(below controller: UIViewController?) -> [UINavigationController] {
        guard let controller else { return [] }
        let own = (controller as? UINavigationController).map { [$0] } ?? []
        return own + controller.children.flatMap { stacks(below: $0) }
    }

    /// The titles of the screens of every stack of `window`, outer first (a collapsed split nests its detail stack in another).
    private func screens(_ window: UIWindow) -> [String] {
        stacks(below: window.rootViewController).flatMap(\.viewControllers).compactMap(\.navigationItem.title).filter { !$0.isEmpty }
    }

    /// Activates the row labelled `label`, as VoiceOver's double tap does.
    private func activate(_ label: String, in window: UIWindow) -> Bool {
        HostedAccessibility.elements(under: window).contains { $0.accessibilityLabel == label && $0.accessibilityActivate() }
    }

    /// A change the Thème screen makes: a theme of the gallery (themes of one family and of two variants), or the mode.
    enum Change: CaseIterable, CustomTestStringConvertible {
        case ogClairToOGGris, ogGrisToSwift, swiftToOGClair, darkToLight

        var testDescription: String { "\(self)" }

        /// The state the screen opens in.
        @MainActor func start(_ model: ThemeSettingsModel) {
            switch self {
            case .ogClairToOGGris: model.select(model.catalog.theme(id: "og-clair"))
            case .ogGrisToSwift: model.select(model.catalog.theme(id: "og-gris"))
            case .swiftToOGClair: model.select(model.catalog.theme(id: "swift"))
            case .darkToLight:
                model.select(model.catalog.theme(id: "swift"))
                model.mode = .dark
            }
        }

        /// The change, as the screen's gallery or mode tiles make it.
        @MainActor func apply(_ model: ThemeSettingsModel) {
            switch self {
            case .ogClairToOGGris: model.select(model.catalog.theme(id: "og-gris"))
            case .ogGrisToSwift: model.select(model.catalog.theme(id: "swift"))
            case .swiftToOGClair: model.select(model.catalog.theme(id: "og-clair"))
            case .darkToLight: model.mode = .light
            }
        }
    }

    /// Whether every stack of `window` is still, no push or pop running.
    private func isStill(_ window: UIWindow) -> Bool {
        stacks(below: window.rootViewController).allSatisfy { $0.transitionCoordinator == nil }
    }

    /// Opens Réglages › Thème, makes the change, and checks that the same screens are shown, Thème on top. On dev-swift 5e378ff2
    /// a theme change from or to Legacy left the Plus tab on the Plus list (Réglages and Thème popped); a change between two
    /// gallery themes (OG clair → OG gris) kept them, as every change now does.
    @Test(arguments: Change.allCases, Layout.allCases)
    func aThemeChangeKeepsTheThemeScreenOpen(change: Change, layout: Layout) async throws {
        HostedAccessibility.beginAutomation()
        defer { HostedAccessibility.endAutomation() }
        let theme = ThemeSettingsModel(store: InMemorySettingsStore())
        change.start(theme)
        let scene = try #require(UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        // Tall enough for the lazy form to build the « Thème » row.
        window.frame = CGRect(x: 0, y: 0, width: layout.width, height: 4000)
        window.rootViewController = UIHostingController(rootView: Host(theme: theme, layout: layout))
        window.isHidden = false
        defer { window.isHidden = true }

        try #require(await until(timeout: .seconds(20)) { screens(window).last == "Réglages" }, "\(screens(window))")
        try #require(await until(timeout: .seconds(20)) { activate(SettingsDestination.theme.title, in: window) }, "no « Thème » row")
        try #require(await until(timeout: .seconds(20)) { screens(window).last == "Thème" }, "Thème not pushed: \(screens(window))")
        // The push ends before the change, as a user's tap on a theme comes after it.
        try #require(await until(timeout: .seconds(20)) { isStill(window) }, "push still running")
        let shown = screens(window)

        change.apply(theme)
        // A pop starts at the update after the change and removes its screens at once (measured on 5e378ff2 with 1.5 s here);
        // a screen that stays is still there after that update and any transition.
        try? await Task.sleep(for: .milliseconds(400))
        _ = await until(timeout: .seconds(5)) { isStill(window) }
        #expect(screens(window) == shown, "\(layout), \(change): \(shown) became \(screens(window))")
    }
}
