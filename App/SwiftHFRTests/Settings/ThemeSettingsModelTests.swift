// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRModels
import HFRStorage
@testable import SwiftHFR
import SwiftUI
import Testing

/// The "Thème" settings (LOT-121, LOT-188) over the legacy keys: what an update shows, and what each change writes.
@MainActor
struct ThemeSettingsModelTests {
    @Test func emptyStoreShowsTheDefaultThemeFollowingIOS() {
        let model = ThemeSettingsModel(store: InMemorySettingsStore())
        #expect(model.mode == .system)
        #expect(model.theme.id == ThemeDefinition.defaultID && model.themeID == nil)
        #expect(model.appearance.themeVariants == model.theme.variants)
    }

    /// #1026: the Legacy theme is gone. A store that chose it (a member's pick, or `DefaultLookMigration` of an upgrade) opens on
    /// the default theme, with its colours: no theme without tokens, no crash; the stored id stays until the user picks a theme.
    @Test func aStoredLegacyThemeReadsAsTheDefaultTheme() throws {
        let store = InMemorySettingsStore([
            "theme_id": .string("legacy"), "theme_day_color_action": .string("{1.000, 0.350, 0.350, 1.000}"),
            "theme_night_brightness": .double(0.4), "theme_dark_style": .int(2), "theme_light_style": .int(1)
        ])
        let model = ThemeSettingsModel(store: store)
        #expect(model.theme.id == ThemeDefinition.defaultID)
        #expect(model.appearance.themeVariants == model.theme.variants && model.appearance.themeVariants != nil)
        #expect(model.appearance.themeListStyle == model.theme.listStyle)
        // Legacy's own colours are ignored on read and left as they are.
        #expect(model.appearance.dayAccent == ThemeAppearance.standard.dayAccent)
        #expect(model.appearance.darkBrightness == 1 && model.appearance.darkStyle == .standard)
        #expect(store.rawValue(forKey: "theme_id") == .string("legacy"))
        // Picking a theme stores it as usual.
        let swift = try #require(model.catalog.themes.first { $0.id == "swift" })
        model.select(swift)
        #expect(store.rawValue(forKey: "theme_id") == .string("swift"))
        #expect(ThemeSettingsModel(store: store).theme.id == "swift")
    }

    /// No theme of the gallery is the Legacy theme, and no theme lacks colours (#1026).
    @Test func theGalleryHasNoLegacyTheme() {
        let model = ThemeSettingsModel(store: InMemorySettingsStore())
        #expect(!model.catalog.themes.contains { $0.id == "legacy" || $0.name == "Legacy" })
        let gallery = ThemeGallery.groups(of: model.catalog.galleryFamilies).flatMap(\.themes)
        #expect(!gallery.isEmpty && !gallery.contains { $0.id == "legacy" })
    }

    @Test(arguments: [
        (AutoThemeMode.system.rawValue, 1, ThemeSettingsModel.Mode.system),
        (AutoThemeMode.manual.rawValue, 0, ThemeSettingsModel.Mode.light),
        (AutoThemeMode.manual.rawValue, 1, ThemeSettingsModel.Mode.dark)
    ])
    func theLegacyAppearanceKeysAreRead(autoTheme: Int, theme: Int, expected: ThemeSettingsModel.Mode) {
        let store = InMemorySettingsStore(["auto_theme": .int(autoTheme), "theme": .int(theme), "theme_id": .string("swift")])
        let model = ThemeSettingsModel(store: store)
        #expect(model.mode == expected)
    }

    @Test func aManualThemeForcesItsSchemeAndSurvivesARelaunch() {
        // Swift has a light and a dark variant: the picker decides (a single-variant theme imposes its own scheme).
        let store = InMemorySettingsStore(["theme_id": .string("swift")])
        let model = ThemeSettingsModel(store: store)
        model.mode = .dark
        #expect(model.preferredColorScheme == .dark)
        #expect(store.rawValue(forKey: "auto_theme") == .int(0))
        #expect(store.rawValue(forKey: "theme") == .int(1))
        // A relaunch reads the same store.
        #expect(ThemeSettingsModel(store: store).preferredColorScheme == .dark)

        model.mode = .light
        #expect(ThemeSettingsModel(store: store).preferredColorScheme == .light)
        model.mode = .system
        #expect(store.rawValue(forKey: "auto_theme") == .int(3))
        // Following iOS keeps the manual variant, as legacy did.
        #expect(store.rawValue(forKey: "theme") == .int(0))
        #expect(ThemeSettingsModel(store: store).preferredColorScheme == nil)
    }

    @Test func creatingTheModelWritesNothing() {
        for store in [InMemorySettingsStore(), InMemorySettingsStore(["theme_id": .string("legacy")])] {
            let before = store.rawValue(forKey: "theme_id")
            _ = ThemeSettingsModel(store: store)
            for key in ["auto_theme", "theme", "theme_day_color_action", "theme_night_color_action", "theme_night_brightness"] {
                #expect(store.rawValue(forKey: key) == nil, "\(key)")
            }
            #expect(store.rawValue(forKey: "theme_id") == before)
        }
    }

    // MARK: Swift tint (#1027)

    @Test func aSwiftChoiceWithNoTintReadsAsVioletAndWritesNothing() {
        let store = InMemorySettingsStore(["theme_id": .string("swift")])
        let model = ThemeSettingsModel(store: store)
        #expect(model.tint == .violet && model.tintValue == nil)
        #expect(model.appearance.themeVariants == model.theme.variants)
        #expect(store.rawValue(forKey: "theme_tint") == nil)
    }

    @Test func anUnknownStoredTintReadsAsViolet() {
        let store = InMemorySettingsStore(["theme_id": .string("swift"), "theme_tint": .string("magenta")])
        let model = ThemeSettingsModel(store: store)
        #expect(model.tint == .violet)
        #expect(model.appearance.themeVariants == model.theme.variants)
        // Left as stored, never rewritten.
        #expect(store.rawValue(forKey: "theme_tint") == .string("magenta"))
    }

    @Test(arguments: [ThemeTint.navy, .cyan, .green])
    func selectingATintStoresItAndTintsTheSwiftThemeOnly(tint: ThemeTint) {
        let store = InMemorySettingsStore(["theme_id": .string("swift")])
        let model = ThemeSettingsModel(store: store)
        model.select(tint)
        #expect(store.rawValue(forKey: "theme_tint") == .string(tint.rawValue))
        #expect(model.appearance.themeVariants == model.theme.variants(tinted: tint))
        #expect(model.appearance.themeVariants != model.theme.variants)
        // Another theme keeps its own accent, and the tint stays stored for when Swift comes back.
        model.select(model.catalog.theme(id: "og-gris"))
        #expect(model.appearance.themeVariants == model.theme.variants)
        #expect(model.tint == tint)
    }
}
