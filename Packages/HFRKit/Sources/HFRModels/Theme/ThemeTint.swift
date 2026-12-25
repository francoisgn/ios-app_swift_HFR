// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation

/// The four fixed accent tints of the Swift theme (#1027, ADR 0017 C2, operator 2026-12-11): soft violet (the theme's own
/// accent), soft navy blue, soft cyan blue and soft green. A tint replaces the colours that carry the accent, in light and in
/// dark, and nothing else: each pair meets the contrast rules of THEMES.md §3 on the Swift surfaces (`ThemeTintTests`).
public enum ThemeTint: String, Sendable, Hashable, CaseIterable {
    /// Soft violet: today's accent, and what a Swift choice saved without a tint reads as.
    case violet
    /// Soft navy blue.
    case navy
    /// Soft cyan blue.
    case cyan
    /// Soft green.
    case green

    /// The tint nothing stored, and a stored value no tint has, read as (never a crash).
    public static let `default` = ThemeTint.violet

    /// The tint stored as `value`: nil, an empty string or a value no tint has read as `default`.
    public init(storedValue value: String?) {
        self = value.flatMap(ThemeTint.init(rawValue:)) ?? .default
    }

    /// The label under the tint's swatch.
    public var title: String {
        switch self {
        case .violet: "Violet doux"
        case .navy: "Bleu marine doux"
        case .cyan: "Bleu cyan doux"
        case .green: "Vert doux"
        }
    }

    /// The tokens a tint sets in one variant; every other token stays the theme's.
    public struct Colors: Sendable, Hashable {
        /// `accent`, `unread` and `quoteBorder`: fills and bars.
        public let accent: ThemeRGB
        /// `accentText` and `link`: the tint as text or glyph.
        public let accentText: ThemeRGB
        /// `onAccent` and `onUnread`: content drawn on `accent`.
        public let onAccent: ThemeRGB
        /// `selection`: the selected row, a pale (light) or deep (dark) wash of the tint.
        public let selection: ThemeRGB

        /// The colours written as `#RRGGBB`; a malformed one reads as black (the table above is held by `ThemeTintTests`).
        init(_ accent: String, _ accentText: String, _ onAccent: String, _ selection: String) {
            func color(_ hex: String) -> ThemeRGB { ThemeRGB(hex: hex) ?? ThemeRGB(red: 0, green: 0, blue: 0) }
            self.accent = color(accent)
            self.accentText = color(accentText)
            self.onAccent = color(onAccent)
            self.selection = color(selection)
        }
    }

    /// The colours of this tint in the light (`inLight`) or dark variant of the Swift theme.
    public func colors(inLight: Bool) -> Colors {
        switch (self, inLight) {
        case (.violet, true): Colors("#5B4BE0", "#5B4BE0", "#FFFFFF", "#E6E3FB")
        case (.violet, false): Colors("#C26BF2", "#DCA9F7", "#1C1F2B", "#3A2F55")
        case (.navy, true): Colors("#2F4F9E", "#2F4F9E", "#FFFFFF", "#DDE5F7")
        case (.navy, false): Colors("#7F9FE8", "#A9BEF0", "#1C1F2B", "#2A3A5E")
        case (.cyan, true): Colors("#006E8F", "#006E8F", "#FFFFFF", "#D6EEF6")
        case (.cyan, false): Colors("#3FB6DC", "#8AD3EB", "#1C1F2B", "#1B3B49")
        case (.green, true): Colors("#26704A", "#26704A", "#FFFFFF", "#DAF0E2")
        case (.green, false): Colors("#58C27F", "#8EDBA9", "#1C1F2B", "#1B422E")
        }
    }
}

extension ThemeDefinition {
    /// The id of the one theme that takes a tint (#1027): Swift.
    public static let tintableID = "swift"

    /// Whether the tint picker applies: only the Swift theme takes one; the other themes keep their own accent.
    public var isTintable: Bool { id == Self.tintableID }

    /// The variants as drawn with `tint`: this theme's own for a theme that takes none and for soft violet (the file's accent,
    /// which `ThemeTintTests` holds equal to `ThemeTint.violet`); else the accent tokens replaced in each variant.
    public func variants(tinted tint: ThemeTint) -> Variants {
        guard isTintable, tint != .violet else { return variants }
        switch variants {
        case let .lightDark(light, dark):
            return .lightDark(light: light.tinted(tint.colors(inLight: true)), dark: dark.tinted(tint.colors(inLight: false)))
        case let .single(tokens):
            return .single(tokens.tinted(tint.colors(inLight: tokens.isLight)))
        }
    }
}

extension ThemeTokens {
    /// These tokens with the accent ones of `colors`: `accent`, `unread` and `quoteBorder` take its accent, `accentText` and
    /// `link` its accent text, `onAccent` and `onUnread` its content colour, `selection` its wash.
    func tinted(_ colors: ThemeTint.Colors) -> ThemeTokens {
        ThemeTokens(
            copying: self, accent: colors.accent, accentText: colors.accentText, onAccent: colors.onAccent,
            selection: colors.selection
        )
    }
}
