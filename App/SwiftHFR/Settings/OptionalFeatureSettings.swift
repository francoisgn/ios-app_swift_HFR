// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRStorage
import Observation

/// The switches of the options legacy has no counterpart for (`OptionalFeature`), one instance for the whole app (`SwiftHFRApp`
/// owns it, #903): views and models read a flag here, never a raw `UserDefaults` key. Each value is read at creation and written
/// back on a change only, so creating the model writes nothing.
@MainActor
@Observable
final class OptionalFeatureSettings {
    private let store: any SettingsStore
    /// What the user chose; a feature with no entry follows its default (`OptionalFeature.defaultValue(on:)`).
    private var stored: [OptionalFeature: Bool]

    /// Reads every switch from `store`.
    init(store: any SettingsStore) {
        self.store = store
        stored = Dictionary(uniqueKeysWithValues: OptionalFeature.allCases.compactMap { feature in
            store.rawValue(forKey: feature.setting.key) == nil ? nil : (feature, store.value(for: feature.setting))
        })
    }

    /// Whether `feature` is on: its stored value, its default on `kind` of device when nothing is stored.
    func isOn(_ feature: OptionalFeature, on kind: PhoneDisplayKind = .other) -> Bool {
        stored[feature] ?? feature.defaultValue(on: kind)
    }

    /// Turns `feature` on or off.
    func set(_ feature: OptionalFeature, isOn: Bool) {
        guard stored[feature] != isOn else { return }
        stored[feature] = isOn
        store.set(isOn, for: feature.setting)
    }

    /// `feature` in `settings`, or its default where none is in the environment (previews, hosted tests).
    static func isOn(_ feature: OptionalFeature, in settings: OptionalFeatureSettings?, on kind: PhoneDisplayKind = .other) -> Bool {
        settings?.isOn(feature, on: kind) ?? feature.defaultValue(on: kind)
    }
}
