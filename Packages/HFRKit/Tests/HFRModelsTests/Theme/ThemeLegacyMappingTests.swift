// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import Testing
@testable import HFRModels

/// #1028: a stored `theme_id` that no bundled theme has (the retired `legacy`, nothing, empty, unknown) reads as the OG theme
/// matching the appearance: `og-gris` when dark, `og-clair` otherwise. Known ids pass through. Reading writes nothing.
@Suite struct ThemeLegacyMappingTests {
    private static func catalog(_ ids: [String]) throws -> ThemeCatalog {
        let source = try #require(try JSONSerialization.jsonObject(with: ThemeDefinitionTests.fixture("test-theme")) as? [String: Any])
        let files = try ids.map { id -> (source: String, data: Data) in
            var json = source
            (json["id"], json["name"]) = (id, id)
            return ("\(id).theme.json", try JSONSerialization.data(withJSONObject: json))
        }
        return ThemeCatalog(files: files)
    }

    @Test(arguments: [nil, "", "legacy", "gone"] as [String?])
    func anUnknownIDReadsAsTheOGThemeOfTheAppearance(id: String?) throws {
        let catalog = try Self.catalog(["og-clair", "og-gris", "swift"])
        #expect(catalog.theme(id: id, appearanceIsDark: true).id == "og-gris", "\(id ?? "nil")")
        #expect(catalog.theme(id: id, appearanceIsDark: false).id == "og-clair", "\(id ?? "nil")")
        #expect(ThemeDefinition.fallbackID(appearanceIsDark: true) == "og-gris")
        #expect(ThemeDefinition.fallbackID(appearanceIsDark: false) == "og-clair")
    }

    @Test(arguments: ["og-clair", "og-gris", "swift"], [true, false])
    func aKnownIDPassesThroughWhateverTheAppearance(id: String, dark: Bool) throws {
        let catalog = try Self.catalog(["og-clair", "og-gris", "swift"])
        #expect(catalog.theme(id: id, appearanceIsDark: dark).id == id)
    }

    /// A catalog without og-gris (a bundle missing its file) still answers with a theme: the default.
    @Test func aMissingOGGrisFileFallsBackToTheDefault() throws {
        let catalog = try Self.catalog(["og-clair"])
        #expect(catalog.theme(id: "legacy", appearanceIsDark: true).id == ThemeDefinition.defaultID)
    }

    @Test func theOldReadKeepsReadingTheDefault() throws {
        let catalog = try Self.catalog(["og-clair", "og-gris"])
        #expect(catalog.theme(id: "legacy").id == "og-clair")
    }
}
