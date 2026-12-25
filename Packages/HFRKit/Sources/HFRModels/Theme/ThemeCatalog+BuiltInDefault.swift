// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation

extension ThemeCatalog {
    /// The default theme as the catalog knows it even without its file (#1026): a copy of `og-clair.theme.json` as it was when
    /// the Legacy theme, the catalog's old built-in, went away. It only stands in when no file carries `ThemeDefinition.defaultID`
    /// (the app bundles that file: `ThemeDefinitionTests` holds it), so a later change of the file needs no change here.
    public static let builtInDefault: ThemeDefinition = {
        do {
            return try JSONDecoder().decode(ThemeDefinition.self, from: Data(builtInDefaultFile.utf8))
        } catch {
            // A constant of this file, decoded by `aCatalogWithoutTheDefaultFileStillHasTheDefaultTheme`: never user data.
            preconditionFailure("The built-in default theme does not decode: \(error)")
        }
    }()

    private static let builtInDefaultFile = #"""
        {
          "id": "og-clair",
          "name": "OG clair",
          "family": "OG Web",
          "credit": "d'après le forum HFR (thème web)",
          "fontDesign": "default",
          "decorations": null,
          "listStyle": "ogTable",
          "variants": {
            "any": {
              "background": "#FFFFFF",
              "surface": "#F7F7F7",
              "surfaceRaised": "#001932",
              "title": "#001932",
              "textPrimary": "#000000",
              "textSecondary": "#4B5762",
              "sectionHeader": "#000080",
              "accent": "#F18F18",
              "accentText": "#000080",
              "onAccent": "#000000",
              "separator": "#C0C0C0",
              "groupOutline": "#949494",
              "link": "#000080",
              "quoteBackground": "#FFFFFF",
              "quoteBorder": "#C0C0C0",
              "codeBackground": "#FFFFFF",
              "codeText": "#000000",
              "unread": "#CC0000",
              "onUnread": "#FFFFFF",
              "spoilerBackground": "#FFFFFF",
              "spoilerText": "#000000",
              "selection": "#C9CAF5",
              "headerBand": "#001932",
              "onHeaderBand": "#FFFFFF",
              "alternateCell": "#DEDFDF",
              "meta": "#434F5A",
              "pageBar": "#C2C3F4",
              "onPageBar": "#000080"
            }
          }
        }
        """#
}
