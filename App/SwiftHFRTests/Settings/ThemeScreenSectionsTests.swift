// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
@testable import SwiftHFR
import Testing

/// #1833: Réglages › Thème reads Swift on its own, then Rétro and OG Web, and « Thèmes de saison » last, with the two toggles all
/// year (#1026: the Legacy section left with the Legacy theme).
@MainActor
struct ThemeScreenSectionsTests {
    @Test func classiquesIsSplitSoSwiftStandsAlone() {
        let groups = ThemeGallery.groups(of: ThemeCatalog.bundled.galleryFamilies)
        #expect(groups.map(\.title) == ["Swift", "Rétro", "OG Web"])
        #expect(groups[0].themes.map(\.id) == ["swift"])
        #expect(groups[1].themes.count >= 1)
    }

    private static func source(_ file: String) throws -> String {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "SwiftHFR/Settings/\(file)")
        return try String(contentsOf: url, encoding: .utf8)
    }

    @Test func theScreenOrdersTheGalleryThenSeasonsLast() throws {
        let text = try Self.source("ThemeSettingsView.swift")
        let marks = ["ThemeTintPicker()", "ThemeGallery()", "SeasonalThemesSection(model: seasonal)"]
        let positions = try marks.map { try #require(text.range(of: $0), "missing \($0)").lowerBound }
        #expect(positions == positions.sorted())
        #expect(!text.contains("if seasonal.isSelectable {"), "the seasonal section shows all year")
        // #1027: the tint rows show only while Swift is the gallery's theme.
        #expect(text.contains("if theme.theme.isTintable { ThemeTintPicker() }"))
    }

    @Test func theSeasonalPickIsInSeasonOnlyAndTheTogglesStay() throws {
        let text = try Self.source("Seasons/SeasonalThemesSection.swift")
        let pick = try #require(text.range(of: "if model.isSelectable {")).lowerBound
        // The pick's block ends at its `.labelsHidden()` and closing brace: both toggles come after it, so they stay out of season.
        let pickEnd = try #require(text.range(of: ".labelsHidden()\n            }")).upperBound
        let autoToggle = try #require(text.range(of: "Toggle(\"Thèmes de saison automatiques\"")).lowerBound
        let animations = try #require(text.range(of: "Toggle(\"Animations de saison\"")).lowerBound
        #expect(pick < pickEnd && pickEnd < autoToggle && autoToggle < animations)
    }
}
