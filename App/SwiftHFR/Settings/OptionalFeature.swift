// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRStorage

/// An option of HFR β that legacy has no counterpart for (#903): a switch in the section of Réglages it goes with. The four were
/// on a page of their own, « Expérimental », until francoisgn/ios-app_swift_HFR#1226; their keys keep that word, so an update keeps
/// every choice.
enum OptionalFeature: String, CaseIterable, Identifiable, Sendable {
    // One case per line, in the order of Réglages: `tooling/roadmap/weekly/build.py` reads them.
    case denseRows
    case searchTab
    case mpDarkTopic
    case pageBubble

    var id: Self { self }

    /// The option's device key (ADR 0013 matrix E, Device-only).
    var setting: Setting<Bool> {
        switch self {
        case .denseRows: SettingKey.experimentalDenseRows
        case .searchTab: SettingKey.experimentalSearchTab
        case .mpDarkTopic: SettingKey.experimentalMPDarkTopic
        case .pageBubble: SettingKey.experimentalPageBubble
        }
    }

    /// Whether the option is on while the user has not chosen, on this kind of display. Off everywhere but one case: the page bubble
    /// is on by default on the iPhone Duo (operator, 2026-12-09, #1831), where the title that carries the page choice is far from
    /// the thumb. The user's own choice, either way, always wins.
    func defaultValue(on kind: PhoneDisplayKind) -> Bool {
        switch self {
        case .pageBubble: kind != .other
        default: setting.defaultValue
        }
    }

    /// The issue that owns the option.
    var issue: Int {
        switch self {
        case .denseRows: 905
        case .searchTab: 896
        case .mpDarkTopic: 1014
        case .pageBubble: 1690
        }
    }

    /// The switch's label.
    var title: String {
        switch self {
        case .denseRows: "Lignes denses"
        case .searchTab: "Recherche dans la barre"
        case .mpDarkTopic: MPDarkTopic.title
        case .pageBubble: PageBubbleOption.title
        }
    }

    /// What the switch changes, shown under the ⓘ and read by VoiceOver.
    var explanation: String {
        switch self {
        case .denseRows:
            "Sujets et MP sur des lignes plus serrées : point et icône de drapeau devant le titre, dernier posteur, infos sur une seule "
                + "ligne, sans « il y a » ni nombre de réponses, titres de section en gras. Désactivé : infos sur deux colonnes, sans "
                + "point ni icône devant le titre."
        case .searchTab:
            // `RootNavigationView.usesSidebarRoot`: the sidebar takes the place of the bar, and has no Recherche tab.
            "Ajoute un onglet Recherche à gauche de Plus dans la barre d'onglets. Désactivé, ou avec la barre latérale (iPad, "
                + "iPhone Duo déplié) : la recherche reste dans Plus."
        case .mpDarkTopic: MPDarkTopic.explanation
        case .pageBubble: PageBubbleOption.explanation
        }
    }
}
