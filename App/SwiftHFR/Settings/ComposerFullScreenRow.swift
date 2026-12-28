// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import SwiftUI

/// The « Ouvrir en plein écran par défaut » row of Réglages › Rédaction (#1034, operator 2026-12-13): the switch and an ⓘ that
/// shows, under the row, what each position does. The composer reads it at every opening (`ReplyComposerView`, `ComposerHeight`).
struct ComposerFullScreenRow: View {
    @Bindable var general: GeneralSettingsModel
    /// Starts the row with its explanation shown (hosted tests cannot tap).
    var showsExplanation = false

    /// The switch's title.
    static let title = "Ouvrir en plein écran par défaut"
    /// The accessibility label of the ⓘ.
    static let infoLabel = "À propos de l’ouverture en plein écran"
    /// What each position does. A new message and a new topic open full screen either way (#1137); an iPad always does.
    static let explanation = [
        "Activé : une réponse, une citation ou une modification ouvre l’éditeur en plein écran ; le bouton en haut de "
            + "l’éditeur le réduit au-dessus du clavier.",
        "Désactivé : l’éditeur s’ouvre au-dessus du clavier, la page restant visible ; le même bouton l’agrandit.",
        "Un nouveau message ou un nouveau sujet s’ouvre toujours en plein écran, comme l’éditeur sur iPad."
    ]

    var body: some View {
        SettingsInfoRow(infoLabel: Self.infoLabel, isExplained: showsExplanation) {
            Toggle(Self.title, isOn: $general.composerOpensFullScreen)
        } explanation: {
            SettingsInfoText(Self.explanation)
        }
    }
}
