// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels

/// « Signaler » on an Alertes Qualitay row (#1123, App Review guideline 1.2): the alert's own title and comments are held by a
/// community service that HFR's moderators do not run, so « Alerter » cannot reach them. The report goes through the app's support
/// page (`AppWebPage.support`), whose requests the app's maintainer reads and passes on to the service.
enum QualityAlertReport {
    /// The entry of the row's menu.
    static let entryTitle = "Signaler"
    /// SF Symbol of the entry, « Alerter »'s in the message menu.
    static let symbol = "exclamationmark.bubble"
    /// The question before the page opens.
    static let title = "Signaler cette alerte ?"
    /// What happens next, said before anything is copied or opened: a request there is public and needs a GitHub account.
    static let message = "Le texte des Alertes Qualitay est tenu par un service communautaire, pas par le forum. "
        + "La page d’assistance de HFR β va s’ouvrir et la référence de l’alerte (titre, date, lien) sera copiée : colle-la "
        + "dans une demande en disant ce qui pose problème, nous la transmettrons au service. La demande est publique et "
        + "nécessite un compte GitHub."

    /// What names the alert in the request: its title and date, since the link is the forum message's, not the alert's own. The
    /// initiator's pseudo is left out: the request is public, and the service finds the alert without it.
    static func reference(of item: AQFeedItem) -> String {
        let date = item.publishedAt.map { " du \($0.formatted(.iso8601))" } ?? ""
        return "Alerte Qualitay « \(item.title) »\(date), sur le message \(item.link.absoluteString)"
    }

    /// The user confirmed: the alert's reference goes on the pasteboard through `copy`, and the support page is what to open.
    @MainActor
    static func confirm(
        _ row: QualityAlertsModel.Row, defaultBrowser: Bool, copy: @MainActor (String) -> Void = { LinkClipboard.copy(text: $0) }
    ) -> WebLinkAction {
        copy(reference(of: row.item))
        return AppWebPage.support.action(defaultBrowser: defaultBrowser)
    }
}
