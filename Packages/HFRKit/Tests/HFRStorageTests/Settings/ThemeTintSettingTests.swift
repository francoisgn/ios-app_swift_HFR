// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Testing
@testable import HFRStorage

/// #1027: the Swift theme's tint is stored as a plain string and read back as stored.
@Suite struct ThemeTintSettingTests {
    @Test func theTintIsReadAsStored() {
        let store = InMemorySettingsStore()
        // Nothing stored and an empty value read as nil; any other string is kept as stored.
        #expect(InMemorySettingsStore().value(for: SettingKey.themeTint) == nil)
        #expect(InMemorySettingsStore(["theme_tint": .string("")]).value(for: SettingKey.themeTint) == nil)
        #expect(InMemorySettingsStore(["theme_tint": .string("gone")]).value(for: SettingKey.themeTint) == "gone")
        store.set("navy", for: SettingKey.themeTint)
        #expect(store.value(for: SettingKey.themeTint) == "navy")
    }
}
