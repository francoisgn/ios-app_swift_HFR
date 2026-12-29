// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRModels
import HFRStorage
@testable import SwiftHFR
import Testing

/// « Images » in Réglages › Sujets (#902), and what an update does to the switch that was over it, « Chargement des images »
/// (`experimental.imageLoadingChoice`, francoisgn/ios-app_swift_HFR#1226): on, the stored choice stays in force; off or never
/// touched, images always load, whatever `display_images` holds, until the member chooses.
@MainActor
struct ImageLoadingChoiceTests {
    /// Every state an earlier build may have left: the old switch, the old choice.
    struct Stored: CustomTestStringConvertible, Sendable {
        let oldSwitch: SettingRawValue?
        let choice: SettingRawValue?

        var testDescription: String { "switch \(oldSwitch.map { "\($0)" } ?? "absent"), choice \(choice.map { "\($0)" } ?? "absent")" }

        /// The mode that must be shown and applied after the update.
        var expected: ImageDisplayMode {
            guard oldSwitch == .bool(true) else { return .always }
            return switch choice {
            case .string("no"): .never
            case .string("wifi"): .wifiOnly
            default: .always
            }
        }

        var store: InMemorySettingsStore {
            var values: [String: SettingRawValue] = [:]
            values["experimental.imageLoadingChoice"] = oldSwitch
            values["display_images"] = choice
            return InMemorySettingsStore(values)
        }
    }

    nonisolated static let everyState: [Stored] = {
        let switches: [SettingRawValue?] = [nil, .bool(false), .bool(true)]
        let choices: [SettingRawValue?] = [nil, .string("yes"), .string("no"), .string("wifi"), .string("nonsense")]
        return switches.flatMap { old in choices.map { Stored(oldSwitch: old, choice: $0) } }
    }()

    /// The picker shows what the reader applies, at the first launch and at the next ones, and reading writes nothing.
    @Test(arguments: everyState)
    func anUpdateShowsAndAppliesTheModeThatWasInForce(stored: Stored) {
        let store = stored.store
        for _ in 0..<2 {
            LegacySettingsNormalizer.run(on: store)
            #expect(TopicsSettingsModel(store: store).imageLoading == stored.expected)
            #expect(ReaderSettings.autoLoad(store: store) == ImageAutoLoad(setting: stored.expected))
        }
        #expect(store.rawValue(forKey: "experimental.imageLoadingChoice") == stored.oldSwitch)
        #expect(store.rawValue(forKey: "display_images") == stored.choice)
    }

    /// From every state, a choice made in the picker is applied at once and kept at the next launch.
    @Test(arguments: everyState, ImageDisplayMode.allCases)
    func aNewChoiceIsAppliedAndKept(stored: Stored, chosen: ImageDisplayMode) {
        let store = stored.store
        let model = TopicsSettingsModel(store: store)
        model.imageLoading = chosen
        #expect(ReaderSettings.autoLoad(store: store) == ImageAutoLoad(setting: chosen))
        LegacySettingsNormalizer.run(on: store)
        #expect(TopicsSettingsModel(store: store).imageLoading == chosen)
        #expect(ReaderSettings.autoLoad(store: store) == ImageAutoLoad(setting: chosen))
    }

    /// The reader reads the two keys off the main actor, and the app can be killed between two writes: after each one, the mode in
    /// force is the one before the choice or the new one, never the stale value an earlier build stored.
    @Test(arguments: everyState, ImageDisplayMode.allCases)
    func noWriteOfAChoiceEverPutsAStaleModeInForce(stored: Stored, chosen: ImageDisplayMode) {
        let store = AutoLoadSpyStore(stored.store)
        TopicsSettingsModel(store: store).imageLoading = chosen
        let allowed = [stored.expected, chosen].map { ImageAutoLoad(setting: $0) }
        #expect(store.seen.allSatisfy(allowed.contains), "\(store.seen)")
        #expect(store.seen.isEmpty == (stored.expected == chosen), "choosing the mode in force writes nothing")
    }

    @Test func theRowOffersTheThreeModesAndExplainsThem() {
        #expect(ImageDisplayMode.choices.map(\.title) == ["Toujours", "Wi-Fi uniquement", "Jamais (au toucher)"])
        #expect(ImageDisplayMode.choices.map(\.shortTitle) == ["Toujours", "Wi-Fi", "Jamais"], "at accessibility sizes")
        #expect(Set(ImageDisplayMode.choices) == Set(ImageDisplayMode.allCases))
        #expect(ImageLoadingRow.title == "Images")
        #expect(ImageLoadingRow.explanation.contains { $0.hasPrefix("Wi-Fi uniquement") })
        #expect(ImageLoadingRow.explanation.contains { $0.hasPrefix("Jamais") })
    }
}

/// A store that records the reader's image mode after every write (`ImageLoadingChoice.autoLoad`).
private final class AutoLoadSpyStore: SettingsStore, @unchecked Sendable {
    private let base: InMemorySettingsStore
    // Written and read on the test's main actor only.
    var seen: [ImageAutoLoad] = []

    init(_ base: InMemorySettingsStore) { self.base = base }

    func rawValue(forKey key: String) -> SettingRawValue? { base.rawValue(forKey: key) }

    func setRawValue(_ value: SettingRawValue, forKey key: String) {
        base.setRawValue(value, forKey: key)
        seen.append(ImageLoadingChoice.autoLoad(store: self))
    }

    func removeValue(forKey key: String) {
        base.removeValue(forKey: key)
        seen.append(ImageLoadingChoice.autoLoad(store: self))
    }
}
