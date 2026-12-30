// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRStorage
@testable import SwiftHFR
import Testing

/// Réglages › Expérimental (#903): one device key per option, read through `ExperimentalSettings` only, and no dead switch.
@MainActor
struct ExperimentalSettingsTests {
    @Test func everyOptionHasItsOwnDeviceKey() {
        let keys = ExperimentalFeature.allCases.map(\.setting.key)
        #expect(Set(keys).count == keys.count)
        #expect(ExperimentalFeature.allCases.allSatisfy { $0.setting.scope == .device })
        #expect(Set(keys).isSubset(of: Set(SettingKey.allKeys)))
    }

    /// Every option is off by default.
    @Test func everyOptionIsOffByDefault() {
        let settings = ExperimentalSettings(store: InMemorySettingsStore())
        for feature in ExperimentalFeature.allCases { #expect(!settings.isOn(feature), "\(feature)") }
        #expect(!ExperimentalSettings.isOn(.denseRows, in: nil))
    }

    /// « Composer moderne » (#1034) and « Uploader img3 v2 » (francoisgn/ios-app_swift_HFR#1171) left Expérimental: no option reads
    /// their keys any more, and a value an earlier build stored is ignored on read, on or off, never a crash; every other option
    /// still reads its own.
    @Test(arguments: [SettingKey.experimentalModernComposer, SettingKey.experimentalUploaderV2], [false, true])
    func aStoredValueOfARetiredSwitchIsIgnored(retired: Setting<Bool>, stored: Bool) {
        #expect(!ExperimentalFeature.allCases.map(\.setting.key).contains(retired.key))
        let store = InMemorySettingsStore()
        store.set(stored, for: retired)
        store.set(true, for: SettingKey.experimentalDenseRows)
        let settings = ExperimentalSettings(store: store)
        #expect(settings.isOn(.denseRows))
        for feature in ExperimentalFeature.allCases where feature != .denseRows { #expect(!settings.isOn(feature), "\(feature)") }
        #expect(store.rawValue(forKey: retired.key) == .bool(stored), "left as it was")
    }

    @Test func creatingTheModelWritesNothing() {
        let store = InMemorySettingsStore()
        _ = ExperimentalSettings(store: store)
        for feature in ExperimentalFeature.allCases { #expect(store.rawValue(forKey: feature.setting.key) == nil) }
    }

    @Test func aSwitchIsWrittenToItsKeyAndReadBack() {
        let store = InMemorySettingsStore()
        let settings = ExperimentalSettings(store: store)
        settings.set(.denseRows, isOn: true)
        #expect(settings.isOn(.denseRows))
        #expect(store.rawValue(forKey: "experimental.denseRows") == .bool(true))
        #expect(ExperimentalSettings(store: store).isOn(.denseRows))
    }

    /// Every option is listed once built, section by section (#905 built the last hidden one); the enum is declared in that order.
    @Test func everyOptionIsListed() {
        let listed = ExperimentalTheme.listed.flatMap(\.listedFeatures)
        #expect(listed == [.searchTab, .denseRows, .mpDarkTopic, .pageBubble, .imageLoadingChoice])
        #expect(ExperimentalTheme.listed == [.navigation, .lists, .messages, .reader, .imageLoading])
    }

    @Test func everyListedOptionExplainsItself() {
        for feature in ExperimentalFeature.allCases {
            #expect(!feature.title.isEmpty)
            #expect(feature.explanation.contains("Désactivé"), "\(feature): the ⓘ says what the switch-off path is")
        }
    }
}

/// Réglages › Expérimental is one row that opens a page grouped by theme (#971).
@MainActor
struct ExperimentalPageTests {
    @Test func thePageGroupsEveryListedOptionByTheme() {
        let groups = ExperimentalPageLayout.groups()
        // The dense rows (#905) are the « Listes » section, between the tab bar and the messages (enum order).
        #expect(groups.map(\.theme) == [.navigation, .lists, .messages, .reader, .imageLoading])
        #expect(groups == ExperimentalTheme.listed.map { ExperimentalPageLayout.Group(theme: $0, features: $0.listedFeatures) })
        #expect(groups.flatMap(\.features) == ExperimentalFeature.allCases)
        #expect(groups.allSatisfy { group in group.features.allSatisfy { $0.theme == group.theme } })
    }

    /// The row shows when the page has a group, so a theme without a listed option is never a group.
    @Test func aThemeWithoutListedOptionIsLeftOut() {
        let themes = ExperimentalPageLayout.groups().map(\.theme)
        // Whatever is listed: a theme is a group exactly when it has a listed option, so a theme with none is never one.
        #expect(themes == ExperimentalTheme.allCases.filter { !$0.listedFeatures.isEmpty })
        #expect(ExperimentalTheme.allCases.filter { $0.listedFeatures.isEmpty }.allSatisfy { !themes.contains($0) })
        #expect(!ExperimentalPageLayout.groups().isEmpty)
        #expect(ExperimentalPageLayout.groups().allSatisfy { !$0.features.isEmpty })
    }

    /// #1014: the launch migration runs before the switches are read, so a member who had #859's option on sees the dark topic on
    /// at that launch (`SwiftHFRApp.init` creates `ExperimentalSettings` after `LegacySettingsNormalizer.run`).
    @Test func aMigratedDarkTopicChoiceIsReadAtTheSameLaunch() {
        let store = InMemorySettingsStore(["experimental.mpStorageSwitches": .bool(true)])
        #expect(!ExperimentalSettings(store: store).isOn(.mpDarkTopic)) // read before the migration: the bug the order avoids
        LegacySettingsNormalizer.run(on: store)
        #expect(ExperimentalSettings(store: store).isOn(.mpDarkTopic))
    }

    /// The move to a page keeps every key: nothing is read or written under another name.
    @Test func switchesKeepTheirStorageKey() {
        let store = InMemorySettingsStore()
        let settings = ExperimentalSettings(store: store)
        settings.set(.mpDarkTopic, isOn: true)
        #expect(store.rawValue(forKey: "experimental.mpDarkTopic") == .bool(true))
    }
}
