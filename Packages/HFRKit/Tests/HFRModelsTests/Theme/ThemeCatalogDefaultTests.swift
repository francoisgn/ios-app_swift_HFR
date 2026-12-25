// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import Testing
@testable import HFRModels

/// The catalog's order and its default theme (LOT-188, #1663): an unknown id, or the retired Legacy one (#1026), reads as the
/// default theme, which the catalog always has.
@Suite struct ThemeCatalogDefaultTests {
    @Test func theCatalogOrdersByFamilyAndReadsAnUnknownOrRetiredIDAsTheDefault() throws {
        func theme(_ id: String, _ name: String, _ family: String) throws -> (source: String, data: Data) {
            let source = try #require(try JSONSerialization.jsonObject(with: ThemeDefinitionTests.fixture("test-theme")) as? [String: Any])
            var json = source
            (json["id"], json["name"], json["family"]) = (id, name, family)
            return ("\(id).theme.json", try JSONSerialization.data(withJSONObject: json))
        }
        // The Legacy file of the builds before #1026: no variants, so it is left out like any file that does not decode.
        let legacy = try JSONSerialization.data(withJSONObject: ["id": "legacy", "name": "Legacy", "family": "Classiques"])
        let files = [
            try theme("og-clair", "OG clair", "OG Web"), try theme("retro-5250", "Rétro 5250", "Rétro"),
            try theme("swift", "Swift", "Classiques"), try theme("noel-soft", "Noël soft", "Noël"),
            try theme("zz", "Zed", "Autre"), ("bad.theme.json", Data("{".utf8)), try theme("swift", "Swift bis", "Classiques"),
            ("legacy.theme.json", legacy)
        ]
        let catalog = ThemeCatalog(files: files)
        #expect(catalog.themes.map(\.id) == ["swift", "retro-5250", "og-clair", "zz", "noel-soft"])
        #expect(catalog.rejections.map(\.source).sorted() == ["bad.theme.json", "legacy.theme.json", "swift.theme.json"])
        // Nothing stored, an id no file has, and the retired Legacy id all read as the default theme (#1663, #1026).
        for id in [nil, "gone", "legacy"] {
            #expect(catalog.theme(id: id).id == ThemeDefinition.defaultID, "\(id ?? "nil")")
        }
        #expect(catalog.theme(id: "swift").name == "Swift")
        // The gallery hides seasonal families (LOT-166 owns their window).
        #expect(catalog.galleryFamilies.map(\.family) == ["Classiques", "Rétro", "OG Web", "Autre"])
        #expect(catalog.galleryFamilies[0].themes.map(\.id) == ["swift"])
    }

    /// Without the default theme's file the catalog still has it (the built-in copy), so every id reads as a theme with colours:
    /// there is no theme without tokens any more (#1026).
    @Test func aCatalogWithoutTheDefaultFileStillHasTheDefaultTheme() throws {
        for catalog in [ThemeCatalog(files: []), ThemeCatalog(files: [("bad.theme.json", Data("{".utf8))])] {
            #expect(catalog.themes.map(\.id) == [ThemeDefinition.defaultID])
            #expect(catalog.theme(id: nil).id == ThemeDefinition.defaultID && catalog.theme(id: "legacy").id == ThemeDefinition.defaultID)
        }
        let builtIn = ThemeCatalog.builtInDefault
        #expect(builtIn.id == ThemeDefinition.defaultID && builtIn.name == "OG clair")
        #expect(builtIn.contrastViolations.isEmpty, "\(builtIn.contrastViolations.map { "\($0.variant) \($0.violation)" })")
        // A bundled default file wins over the built-in copy.
        let fromFile = ThemeCatalog(files: try ThemeDefinitionTests.bundledFiles()).theme(id: nil)
        #expect(fromFile.id == ThemeDefinition.defaultID)
    }
}
