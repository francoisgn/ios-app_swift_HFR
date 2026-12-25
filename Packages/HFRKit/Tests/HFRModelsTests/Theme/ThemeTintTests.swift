// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import Testing
@testable import HFRModels

/// The Swift theme's four accent tints (#1027, ADR 0017 C2).
@Suite struct ThemeTintTests {
    private static func swiftTheme() throws -> ThemeDefinition {
        let catalog = ThemeCatalog(files: try ThemeDefinitionTests.bundledFiles())
        return try #require(catalog.themes.first { $0.id == ThemeDefinition.tintableID })
    }

    @Test func thereAreFourTintsAndVioletIsTheDefault() {
        #expect(ThemeTint.allCases == [.violet, .navy, .cyan, .green])
        #expect(ThemeTint.default == .violet)
    }

    /// A saved Swift choice with no tint, and a value no tint has, read as violet; neither crashes.
    @Test func nothingStoredAndAnUnknownValueReadAsViolet() {
        #expect(ThemeTint(storedValue: nil) == .violet)
        #expect(ThemeTint(storedValue: "") == .violet)
        #expect(ThemeTint(storedValue: "magenta") == .violet)
        #expect(ThemeTint(storedValue: "NAVY") == .violet)
        for tint in ThemeTint.allCases { #expect(ThemeTint(storedValue: tint.rawValue) == tint) }
    }

    /// Violet is today's accent: the tint table and the theme file say the same, so violet changes nothing.
    @Test func violetIsTheSwiftFilesOwnAccent() throws {
        let theme = try Self.swiftTheme()
        for inLight in [true, false] {
            let tokens = inLight ? theme.variants.light : theme.variants.dark
            let violet = ThemeTint.violet.colors(inLight: inLight)
            #expect(tokens.accent == violet.accent && tokens.unread == violet.accent && tokens.quoteBorder == violet.accent)
            #expect(tokens.accentText == violet.accentText && tokens.link == violet.accentText)
            #expect(tokens.onAccent == violet.onAccent && tokens.onUnread == violet.onAccent)
            #expect(tokens.selection == violet.selection)
        }
        #expect(theme.variants(tinted: .violet) == theme.variants)
    }

    /// Every tint, in light and in dark, meets every contrast rule of THEMES.md §3 on the Swift surfaces.
    @Test func everyTintMeetsEveryContrastRuleInLightAndDark() throws {
        let theme = try Self.swiftTheme()
        for tint in ThemeTint.allCases {
            let drawn = ThemeDefinition(
                id: theme.id, name: theme.name, family: theme.family, author: nil, variants: theme.variants(tinted: tint)
            )
            #expect(drawn.contrastViolations.isEmpty, "\(tint): \(drawn.contrastViolations.map { "\($0.variant) \($0.violation)" })")
        }
    }

    @Test func aTintChangesOnlyTheAccentTokens() throws {
        let theme = try Self.swiftTheme()
        let navy = theme.variants(tinted: .navy)
        #expect(navy != theme.variants)
        for (before, after, inLight) in [(theme.variants.light, navy.light, true), (theme.variants.dark, navy.dark, false)] {
            let colors = ThemeTint.navy.colors(inLight: inLight)
            #expect(after.accent == colors.accent && after.accentText == colors.accentText && after.link == colors.accentText)
            #expect(after.onAccent == colors.onAccent && after.selection == colors.selection)
            #expect(after.background == before.background && after.surface == before.surface)
            #expect(after.textPrimary == before.textPrimary && after.textSecondary == before.textSecondary)
            #expect(after.separator == before.separator && after.quoteBackground == before.quoteBackground)
        }
    }

    @Test func theFourTintsAreDistinct() {
        for inLight in [true, false] {
            #expect(Set(ThemeTint.allCases.map { $0.colors(inLight: inLight).accent }).count == 4)
        }
    }

    /// Only the Swift theme takes a tint: every other bundled theme is drawn as its file says.
    @Test func onlySwiftTakesATint() throws {
        let catalog = ThemeCatalog(files: try ThemeDefinitionTests.bundledFiles())
        for theme in catalog.themes {
            #expect(theme.isTintable == (theme.id == "swift"), "\(theme.id)")
            if !theme.isTintable { #expect(theme.variants(tinted: .green) == theme.variants, "\(theme.id)") }
        }
    }
}
