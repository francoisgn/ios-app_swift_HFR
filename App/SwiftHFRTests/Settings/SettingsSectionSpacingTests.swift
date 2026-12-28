// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

@testable import SwiftHFR
import Testing

/// Réglages' section spacing: 8 pt in compact rows (`AppSettingsView.swift:597` @ 87fe0d1c, #1849), the system's in regular rows
/// (#1026: the Legacy theme's 14 pt left with it).
struct SettingsSectionSpacingTests {
    @Test func compactIsEight() {
        #expect(ListDensity.compact.settingsSectionSpacing == 8)
    }

    @Test func regularKeepsTheSystemSpacing() {
        #expect(ListDensity.regular.settingsSectionSpacing == nil)
    }
}
