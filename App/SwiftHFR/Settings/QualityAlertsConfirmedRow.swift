// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRClient
import SwiftUI

/// The « Alertes confirmées seulement » row of Réglages › Général (#1067): the switch and an ⓘ that says what the badge counts.
struct QualityAlertsConfirmedRow: View {
    @Bindable var general: GeneralSettingsModel
    /// Starts the row with its explanation shown (hosted tests cannot tap).
    var showsExplanation = false

    var body: some View {
        SettingsInfoRow(infoLabel: QualityAlertsConfirmedMessages.infoLabel, isExplained: showsExplanation) {
            Toggle(QualityAlertsConfirmedMessages.title, isOn: $general.qualityAlertsConfirmedOnly)
        } explanation: {
            SettingsInfoText(QualityAlertsConfirmedMessages.explanation)
        }
    }
}

/// The texts of `QualityAlertsConfirmedRow`.
enum QualityAlertsConfirmedMessages {
    /// The switch's title.
    static let title = "Alertes confirmées seulement"

    /// The accessibility label of the ⓘ.
    static let infoLabel = "À propos des alertes confirmées"

    /// What each position does (operator, 2026-12-15, #1067: « confirmée » means reported at least twice).
    static let explanation = [
        "Activé : la pastille de Plus ne compte que les nouvelles Alertes Qualitay signalées au moins "
            + "\(AQClient.confirmedReportCount) fois.",
        "Désactivé : elle compte toutes les nouvelles alertes.",
        "La liste des alertes ne change pas : chaque alerte y dit combien de fois elle a été signalée."
    ]
}
