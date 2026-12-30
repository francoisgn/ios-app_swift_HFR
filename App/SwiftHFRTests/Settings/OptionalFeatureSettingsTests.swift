// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRStorage
@testable import SwiftHFR
import Testing

/// The options that were on the « Expérimental » page (#903) until francoisgn/ios-app_swift_HFR#1226: one device key each, kept by
/// the move, read through `OptionalFeatureSettings` only.
@MainActor
struct OptionalFeatureSettingsTests {
    /// The keys of the builds that had the page: another name would lose every choice.
    @Test func everyOptionKeepsItsDeviceKey() {
        #expect(OptionalFeature.allCases.map(\.setting.key) == [
            "experimental.denseRows", "experimental.searchTab", "experimental.mpDarkTopic", "experimental.pageBubble"
        ])
        #expect(OptionalFeature.allCases.allSatisfy { $0.setting.scope == .device })
        #expect(OptionalFeature.allCases.allSatisfy { SettingKey.allKeys.contains($0.setting.key) })
    }

    /// Never touched, an option keeps its default: off, but for the page bubble on the iPhone Duo (#1831).
    @Test(arguments: [PhoneDisplayKind.other, .duoCover, .duoInner])
    func anUntouchedOptionKeepsItsDefault(kind: PhoneDisplayKind) {
        let store = InMemorySettingsStore()
        LegacySettingsNormalizer.run(on: store)
        let settings = OptionalFeatureSettings(store: store)
        for feature in OptionalFeature.allCases {
            let expected = feature == .pageBubble && kind != .other
            #expect(settings.isOn(feature, on: kind) == expected, "\(feature)")
            #expect(OptionalFeatureSettings.isOn(feature, in: nil, on: kind) == expected, "\(feature)")
            #expect(store.rawValue(forKey: feature.setting.key) == nil, "\(feature): reading writes nothing")
        }
    }

    /// An update with an option on or off keeps it, on every display, and leaves the others alone.
    @Test(arguments: OptionalFeature.allCases, [false, true])
    func anUpdateKeepsTheMembersChoice(feature: OptionalFeature, stored: Bool) {
        let store = InMemorySettingsStore([feature.setting.key: .bool(stored)])
        LegacySettingsNormalizer.run(on: store)
        let settings = OptionalFeatureSettings(store: store)
        for kind in [PhoneDisplayKind.other, .duoCover, .duoInner] {
            #expect(settings.isOn(feature, on: kind) == stored)
        }
        #expect(store.rawValue(forKey: feature.setting.key) == .bool(stored))
        for other in OptionalFeature.allCases where other != feature { #expect(!settings.isOn(other), "\(other)") }
    }

    /// « Composer moderne » (#1034) and « Uploader img3 v2 » (francoisgn/ios-app_swift_HFR#1171) are no longer options: a value an
    /// earlier build stored is ignored on read, on or off, never a crash; every option still reads its own.
    @Test(arguments: [SettingKey.experimentalModernComposer, SettingKey.experimentalUploaderV2], [false, true])
    func aStoredValueOfARetiredSwitchIsIgnored(retired: Setting<Bool>, stored: Bool) {
        #expect(!OptionalFeature.allCases.map(\.setting.key).contains(retired.key))
        let store = InMemorySettingsStore()
        store.set(stored, for: retired)
        store.set(true, for: SettingKey.experimentalDenseRows)
        let settings = OptionalFeatureSettings(store: store)
        #expect(settings.isOn(.denseRows))
        for feature in OptionalFeature.allCases where feature != .denseRows { #expect(!settings.isOn(feature), "\(feature)") }
        #expect(store.rawValue(forKey: retired.key) == .bool(stored), "left as it was")
    }

    @Test func aSwitchIsWrittenToItsKeyAndReadBack() {
        let store = InMemorySettingsStore()
        let settings = OptionalFeatureSettings(store: store)
        settings.set(.denseRows, isOn: true)
        #expect(settings.isOn(.denseRows))
        #expect(store.rawValue(forKey: "experimental.denseRows") == .bool(true))
        #expect(OptionalFeatureSettings(store: store).isOn(.denseRows))
    }

    /// #1014: the launch migration runs before the switches are read, so a member who had #859's option on sees the dark topic on
    /// at that launch (`SwiftHFRApp.init` creates `OptionalFeatureSettings` after `LegacySettingsNormalizer.run`).
    @Test func aMigratedDarkTopicChoiceIsReadAtTheSameLaunch() {
        let store = InMemorySettingsStore(["experimental.mpStorageSwitches": .bool(true)])
        #expect(!OptionalFeatureSettings(store: store).isOn(.mpDarkTopic)) // read before the migration: the bug the order avoids
        LegacySettingsNormalizer.run(on: store)
        #expect(OptionalFeatureSettings(store: store).isOn(.mpDarkTopic))
    }

    /// The ⓘ says what the switch does and what its off position is, in the words of an app that stands on its own.
    @Test func everyOptionExplainsItself() {
        for feature in OptionalFeature.allCases {
            #expect(!feature.title.isEmpty)
            #expect(feature.explanation.contains("Désactivé"), "\(feature): the ⓘ says what the switch-off path is")
            let text = feature.explanation.lowercased()
            #expect(!text.contains("historique") && !text.contains("expérimental"), "\(feature)")
        }
    }

    /// The tab exists in the tab bar only: the ⓘ does not promise it where the root is the sidebar.
    @Test func theSearchTabSaysTheSidebarKeepsTheSearchInPlus() {
        #expect(OptionalFeature.searchTab.explanation.contains("barre latérale (iPad, iPhone Duo déplié) : la recherche reste dans Plus"))
    }
}
