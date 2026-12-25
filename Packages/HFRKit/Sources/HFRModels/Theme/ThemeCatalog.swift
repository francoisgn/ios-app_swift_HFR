// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation

/// The themes the app offers (LOT-188): the decoded theme files, by family then name. The default theme is always among them
/// (`builtInDefault` when no file carries it), so every id reads as a theme with colours (#1026).
public struct ThemeCatalog: Sendable, Equatable {
    /// Every theme, by family then name.
    public let themes: [ThemeDefinition]

    /// A file that could not be decoded, or whose id was already taken; the catalog leaves it out.
    public struct Rejection: Sendable, Equatable, CustomStringConvertible {
        /// Where the file came from (its name).
        public let source: String
        /// Why it was left out.
        public let reason: String

        public var description: String { "\(source): \(reason)" }
    }

    /// The files left out.
    public let rejections: [Rejection]

    /// Builds the catalog from theme files (`source` names each one in `rejections`). A file that does not decode, or a
    /// second file with an id already seen, is left out (the old Legacy file, which has no variants, among them); a missing
    /// default file is replaced by `builtInDefault`.
    public init(files: [(source: String, data: Data)]) {
        var byID: [String: ThemeDefinition] = [:]
        var rejections: [Rejection] = []
        for file in files.sorted(by: { $0.source < $1.source }) {
            do {
                let theme = try JSONDecoder().decode(ThemeDefinition.self, from: file.data)
                guard byID[theme.id] == nil else {
                    rejections.append(Rejection(source: file.source, reason: "duplicate id \(theme.id)"))
                    continue
                }
                byID[theme.id] = theme
            } catch {
                rejections.append(Rejection(source: file.source, reason: String(describing: error)))
            }
        }
        if byID[ThemeDefinition.defaultID] == nil { byID[ThemeDefinition.defaultID] = Self.builtInDefault }
        themes = byID.values.sorted(by: Self.galleryOrder)
        self.rejections = rejections
    }

    /// The theme stored under `id`, or the default theme for nil or an id no file has (THEMES.md §2): the retired Legacy theme's
    /// `legacy` reads as the default (#1026), never as a crash. Same as `theme(id:appearanceIsDark:)` with a light appearance.
    public func theme(id: String?) -> ThemeDefinition { theme(id: id, appearanceIsDark: false) }

    /// The theme stored under `id`; for nil, empty, the retired `legacy` or an id no file has, the OG theme of the appearance read
    /// (`ThemeDefinition.fallbackID(appearanceIsDark:)`: « OG gris » when dark, « OG clair » otherwise, #1028), or the default
    /// theme when the catalog lacks that file. Known ids pass through; nothing is written.
    public func theme(id: String?, appearanceIsDark: Bool) -> ThemeDefinition {
        if let id, let known = themes.first(where: { $0.id == id }) { return known }
        let fallback = ThemeDefinition.fallbackID(appearanceIsDark: appearanceIsDark)
        return themes.first { $0.id == fallback } ?? themes.first { $0.id == ThemeDefinition.defaultID } ?? Self.builtInDefault
    }

    /// The themes the gallery lists, grouped by family in `ThemeDefinition.familyOrder`; seasonal
    /// families are left out (their window is LOT-166's).
    public var galleryFamilies: [(family: String, themes: [ThemeDefinition])] {
        let shown = themes.filter { !ThemeDefinition.seasonalFamilies.contains($0.family) }
        var families: [String] = []
        for theme in shown where !families.contains(theme.family) { families.append(theme.family) }
        return families.sorted { Self.familyRank($0) < Self.familyRank($1) }
            .map { family in (family, shown.filter { $0.family == family }) }
    }

    public static func == (lhs: ThemeCatalog, rhs: ThemeCatalog) -> Bool {
        lhs.themes == rhs.themes && lhs.rejections == rhs.rejections
    }

    private static func familyRank(_ family: String) -> (Int, String) {
        (ThemeDefinition.familyOrder.firstIndex(of: family) ?? ThemeDefinition.familyOrder.count, family)
    }

    private static func galleryOrder(_ lhs: ThemeDefinition, _ rhs: ThemeDefinition) -> Bool {
        let (left, right) = (familyRank(lhs.family), familyRank(rhs.family))
        if left != right { return left < right }
        if lhs.name != rhs.name { return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending }
        return lhs.id < rhs.id
    }
}
