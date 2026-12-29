// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRStorage
@testable import SwiftHFR
import Testing

/// Turning a seasonal theme off gives back the user's theme exactly (LOT-166 acceptance): Noël soft is drawn over the "Thème"
/// settings and never writes them.
@MainActor
struct SeasonalThemeRestoreTests {
    /// A user with every "Thème" key set away from its default.
    static func customisedStore() -> InMemorySettingsStore {
        let store = InMemorySettingsStore()
        let theme = ThemeSettingsModel(store: store)
        theme.mode = .dark
        if let swift = ThemeCatalog.bundled.themes.first(where: { $0.id == "swift" }) { theme.select(swift) }
        return store
    }

    /// The raw value of every fixed key of the catalogue.
    static func snapshot(_ store: any SettingsStore) -> [String: SettingRawValue?] {
        Dictionary(uniqueKeysWithValues: SettingKey.allKeys.map { ($0, store.rawValue(forKey: $0)) })
    }

    @Test func desactiverAtTheArrivalLeavesEveryThemeKeyAsItWas() {
        let store = Self.customisedStore()
        let before = Self.snapshot(store)
        let appearance = ThemeSettingsModel(store: store).appearance
        let clock = SeasonTestClock(1, 12, 2026)
        let model = clock.model(store: store)
        model.sceneDidBecomeActive()
        #expect(model.activeTheme == .noelSoft)
        model.answerArrival(disable: true)
        #expect(Self.snapshot(store) == before)
        #expect(ThemeSettingsModel(store: store).appearance == appearance)
        #expect(appearance.applying(model.activeTheme) == appearance)
    }

    @Test func packingLeavesEveryThemeKeyAsItWas() {
        let store = Self.customisedStore()
        let before = Self.snapshot(store)
        let clock = SeasonTestClock(1, 12, 2026)
        let model = clock.model(store: store)
        model.sceneDidBecomeActive()
        model.answerArrival(disable: false)
        clock.move(to: 27, 12, 2026)
        let later = clock.model(store: store)
        later.sceneDidBecomeActive()
        #expect(later.activeTheme == nil)
        #expect(Self.snapshot(store) == before)
    }

    /// #1026: legacy's red Christmas accent (`Common.swift:610-612, 625-627` @ 87fe0d1c) was drawn over the Legacy theme only;
    /// Noël soft now changes no colour of the user's theme (decision (a), THEMES.md §5).
    @Test func noelSoftChangesNoColourOfTheUsersTheme() {
        let appearance = ThemeSettingsModel(store: Self.customisedStore()).appearance
        #expect(appearance.themeVariants != nil)
        #expect(appearance.applying(.noelSoft) == appearance)
        #expect(appearance.applying(nil) == appearance)
    }
}
