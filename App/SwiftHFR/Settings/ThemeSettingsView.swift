// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
// UI and logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn

import HFRModels
import HFRStorage
import SwiftUI

// Port of HFRswift/Swift/AppSettingsView.swift (themeSection) @ 21173e77. Differences: one appearance picker (ADR 0013 §8);
// a screen behind the "Thème" row (LOT-119 shell) instead of rows inline in the form; the theme gallery after the picker
// (LOT-188, GAP-729: legacy @ 87fe0d1c had two themes, light and dark, `AppSettingsView.swift:421-466`). Legacy's accent hue,
// dark style and brightness went with the Legacy theme (#1026, ADR 0017 C1).
/// The "Thème" settings screen (LOT-121, LOT-188): the appearance, applied live to every screen, then the gallery of themes
/// (seasons last).
struct ThemeSettingsView: View {
    @Environment(ThemeSettingsModel.self) private var theme
    @Environment(SeasonalThemeModel.self) private var seasonal

    var body: some View {
        @Bindable var theme = theme
        Form {
            // The appearance applies to every theme with two variants: it stays first, with no title (#1833).
            ThemedSection {
                ThemeModeTiles(appearance: theme.appearance, mode: $theme.mode)
            } footer: {
                Group {
                    if let drawn = seasonal.drawnTheme, drawn.isEngineTheme {
                        Text("\(drawn.title) est affiché jusqu’à la fin de la saison : ces réglages s’appliqueront ensuite.")
                    } else if theme.appearance.forcedColorScheme != nil {
                        Text("« \(theme.theme.name) » n’a qu’une variante : clair = sombre.")
                    }
                }
            }
            // The Swift theme's four accent tints (#1027): only while Swift is the gallery's theme.
            if theme.theme.isTintable { ThemeTintPicker() }
            // Swift alone, then Rétro, OG Web…, each its own group.
            ThemeGallery()
            // At the bottom: in season the pick and the toggles, out of season the toggles only (legacy's Noël cell,
            // `PlusSettingsViewController.m:112-115` @ 87fe0d1c, was shown in season only).
            SeasonalThemesSection(model: seasonal)
        }
        .navigationTitle("Thème")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview("Thème") {
    ThemedNavigationStack { ThemeSettingsView() }
        .environment(ThemeSettingsModel(store: InMemorySettingsStore()))
        .environment(SeasonalThemeModel(store: InMemorySettingsStore()))
        .environment(GeneralSettingsModel(store: InMemorySettingsStore()))
}
