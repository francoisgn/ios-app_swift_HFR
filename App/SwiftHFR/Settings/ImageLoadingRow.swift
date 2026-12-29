// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRModels
import SwiftUI

/// The « Images » row of Réglages › Sujets (#902, francoisgn/ios-app_swift_HFR#1226): when the images of messages load, and an ⓘ.
struct ImageLoadingRow: View {
    /// The picker's title.
    static let title = "Images"
    /// The info button's accessibility label.
    static let infoLabel = "À propos du chargement des images"
    /// What the choice covers (`ImageOrigin`: the forum's own images always load).
    static let explanation = [
        "Quand charger les images des messages hébergées hors du forum. Les smileys et les avatars se chargent toujours.",
        "Wi-Fi uniquement : sans Wi-Fi, touche une image pour la charger.",
        "Jamais : touche chaque image pour la charger."
    ]

    @Bindable var topics: TopicsSettingsModel
    /// Starts the row with its explanation shown (hosted tests cannot tap).
    var showsExplanation = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        SettingsInfoRow(infoLabel: Self.infoLabel, isExplained: showsExplanation) {
            Picker(Self.title, selection: $topics.imageLoading) {
                ForEach(ImageDisplayMode.choices, id: \.self) { mode in
                    Text(dynamicTypeSize.isAccessibilitySize ? mode.shortTitle : mode.title).tag(mode)
                }
            }
        } explanation: {
            SettingsInfoText(Self.explanation)
        }
    }
}
