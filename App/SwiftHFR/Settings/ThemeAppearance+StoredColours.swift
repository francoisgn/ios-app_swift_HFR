// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors and the legacy authors in CREDITS.md

import HFRStorage
import SwiftUI

/// The member's stored « love » and super-favourite colours (#937): `theme_{day,night}_color_{love,superfavori}`.
extension ThemeAppearance {
    /// Legacy's own defaults, which it writes to the store the first time it reads a key (`ThemeColors.m:33-52`,
    /// `ThemeUserColorStore.defaultColor(forKey:)`, `Common.swift:552-565` @ 87fe0d1c). Data that comes from legacy therefore carries
    /// them as « stored » although the member never chose them: they read as nothing stored, so the default look stays (the pale
    /// super-favourite default would otherwise replace the orange pill).
    static let legacyDefaults: [String: ThemeColor] = [
        "theme_day_color_love": ThemeColor(hue: 0.9, saturation: 0.1, brightness: 1),
        "theme_night_color_love": ThemeColor(hue: 0.9, saturation: 0.9, brightness: 0.3),
        "theme_day_color_superfavori": ThemeColor(hue: 0.13, saturation: 0.08, brightness: 1),
        "theme_night_color_superfavori": ThemeColor(hue: 0.15, saturation: 1, brightness: 0.2)
    ]

    /// `stored` unless it is `legacyDefault` at the three decimals legacy writes (a step of 0.001 of slack for the rounding).
    static func readAsStored(_ stored: ThemeColor?, legacyDefault: ThemeColor) -> ThemeColor? {
        guard let stored else { return nil }
        let pairs = [
            (stored.red, legacyDefault.red), (stored.green, legacyDefault.green), (stored.blue, legacyDefault.blue),
            (stored.alpha, legacyDefault.alpha)
        ]
        return pairs.allSatisfy({ abs($0 - $1) < 0.0015 }) ? nil : stored
    }

    /// Reads the four keys from `store`. An absent or unreadable value (`SettingKey`'s decoding) and legacy's own default read as nil.
    mutating func readStoredColours(from store: any SettingsStore) {
        func read(_ setting: Setting<ThemeColor?>) -> ThemeColor? {
            Self.legacyDefaults[setting.key].flatMap { Self.readAsStored(store.value(for: setting), legacyDefault: $0) }
        }
        dayLoveColor = read(SettingKey.dayLoveColor)
        nightLoveColor = read(SettingKey.nightLoveColor)
        daySuperFavoriteColor = read(SettingKey.daySuperFavoriteColor)
        nightSuperFavoriteColor = read(SettingKey.nightSuperFavoriteColor)
    }

    /// The reader's variables of the stored « love » colours (#937), one pair per variant that has one: the fill (`--app-love-*`) and
    /// the border, the same hue at full saturation and brightness as legacy draws it (`rgba(from: loveColor, addSaturation: 1.0,
    /// addBrightness: 1.0)`, `MessagesView.swift:2848` @ 87fe0d1c). A variant with nothing stored sends nothing: `reader.css`'s
    /// fallbacks are the defaults. The stored opacity is not sent: the page decides how strongly the colour tints (`--love`).
    var readerLoveVariables: [(name: String, value: String)] {
        [("light", dayLoveColor), ("dark", nightLoveColor)].flatMap { variant, color -> [(name: String, value: String)] in
            guard let color else { return [] }
            let hsb = color.hsb
            let border = ThemeColor(hue: hsb.hue, saturation: 1, brightness: 1)
            return [("--app-love-\(variant)", color.cssRGB), ("--app-love-border-\(variant)", border.cssRGB)]
        }
    }

    /// Every « love » variable `readerLoveVariables` can set: a variant without a stored colour has them taken back off the page, so
    /// a colour removed or reset applies live.
    static let loveVariableNames = ["light", "dark"].flatMap { ["--app-love-\($0)", "--app-love-border-\($0)"] }

    /// The love variables of a variant with nothing stored, which the script takes off the page (#937).
    var unsetLoveVariables: [String] {
        let set = Set(readerLoveVariables.map(\.name))
        return Self.loveVariableNames.filter { !set.contains($0) }
    }

    /// The stored super-favourite colour of the variant (#937), or nil for the row's default tint.
    func superFavoriteColor(dark: Bool) -> ThemeColor? { dark ? nightSuperFavoriteColor : daySuperFavoriteColor }
}
