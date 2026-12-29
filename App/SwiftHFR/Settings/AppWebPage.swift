// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation

/// The app's own public pages, opened from Crédits (#1120): the privacy policy, which App Review guideline 5.1.1(i) wants inside
/// the app too, and the support page. The same addresses as the App Store listing (`docs/app-store/fiche.json`).
enum AppWebPage: CaseIterable, Hashable, Sendable {
    case privacyPolicy
    case support

    /// Row title.
    var title: String {
        switch self {
        case .privacyPolicy: "Politique de confidentialité"
        case .support: "Assistance"
        }
    }

    /// SF Symbol of the row.
    var symbol: String {
        switch self {
        case .privacyPolicy: "lock.shield"
        case .support: "questionmark.circle"
        }
    }

    /// The page's public address.
    var address: String {
        switch self {
        case .privacyPolicy: "https://www.francois-g.com/hfr/confidentialite/"
        case .support: "https://www.francois-g.com/hfr/assistance/"
        }
    }

    /// What a tap on the row does, under the « Navigateur par défaut » setting.
    func action(defaultBrowser: Bool) -> WebLinkAction {
        URL(string: address).map { WebLinkAction(url: $0, defaultBrowser: defaultBrowser) } ?? .ignored
    }
}
