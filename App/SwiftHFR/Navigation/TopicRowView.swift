// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRModels
import SwiftUI

// The dense row (`DenseTopicRowView`) is the switch-on path of Réglages › Affichage › « Lignes denses ».
/// Which row the lists draw.
enum TopicRowStyle {
    /// Legacy's row (default): pin and lock before the title, unread-pages pill, "⚑ lue / total" and "dernier posteur - date".
    case legacy
    /// The dense row, Réglages › Affichage › « Lignes denses » (#905).
    case dense

    /// #905: the switch point; off (or no settings in the environment), legacy's row.
    @MainActor static func current(_ features: OptionalFeatureSettings?) -> TopicRowStyle {
        OptionalFeatureSettings.isOn(.denseRows, in: features) ? .dense : .legacy
    }
}

/// One topic row, in the current style. Pure display.
struct TopicRowView: View {
    let topic: TopicSummary
    var isSuperFavorite = false
    var markedRead = false
    var showsFlag = true
    /// The flag colour is drawn as a row tint (`TopicListView.rowTint`).
    var flagIsTinted = false
    /// The time relative dates are told against; nil reads the clock when the row is drawn (`LegacyTopicRowView.now`, #1510).
    var now: Date?
    @Environment(OptionalFeatureSettings.self) private var features: OptionalFeatureSettings?

    var body: some View {
        switch countingBuild(TopicRowStyle.current(features)) {
        case .legacy:
            LegacyTopicRowView(
                topic: topic, isSuperFavorite: isSuperFavorite, flagIsTinted: flagIsTinted, markedRead: markedRead, showsFlag: showsFlag,
                now: now
            )
        case .dense:
            DenseTopicRowView(
                topic: topic, isSuperFavorite: isSuperFavorite, markedRead: markedRead, showsFlag: showsFlag, now: now
            )
        }
    }
}
