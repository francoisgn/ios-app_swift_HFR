// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import SwiftUI

/// The row of an option in Réglages: its switch and its ⓘ, which shows the explanation under it (the shared `SettingsInfoRow`,
/// #1495). Nothing without settings in the environment (previews, hosted tests).
struct OptionalFeatureRow: View {
    let feature: OptionalFeature
    /// Starts the row with its explanation shown (the layout test renders that state).
    var isExplained = false
    @Environment(OptionalFeatureSettings.self) private var settings: OptionalFeatureSettings?
    /// Which display this is: the switch shows what is in force, a default that depends on it included (#1831).
    @Environment(\.phoneDisplayKind) private var displayKind

    /// The ⓘ's VoiceOver label: it names its option, since a section can hold several.
    static func infoLabel(for feature: OptionalFeature) -> String { "À propos de « \(feature.title) »" }

    var body: some View {
        if let settings {
            SettingsInfoRow(infoLabel: Self.infoLabel(for: feature), isExplained: isExplained) {
                Toggle(feature.title, isOn: Binding(
                    get: { settings.isOn(feature, on: displayKind) },
                    set: { settings.set(feature, isOn: $0) }
                ))
            } explanation: {
                Text(feature.explanation)
            }
        }
    }
}
