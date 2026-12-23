import Foundation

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
        + "La page d’assistance de HFR β va s’ouvrir et le lien de l’alerte sera copié : colle-le dans une demande en disant "
        + "ce qui pose problème, nous la transmettrons au service. La demande est publique et nécessite un compte GitHub."

    /// The user confirmed: the alert's link goes on the pasteboard through `copy`, to name the alert in the request, and the
    /// support page is what to open.
    @MainActor
    static func confirm(
        _ row: QualityAlertsModel.Row, defaultBrowser: Bool, copy: @MainActor (URL) -> Void = { LinkClipboard.copy($0) }
    ) -> WebLinkAction {
        copy(row.item.link)
        return AppWebPage.support.action(defaultBrowser: defaultBrowser)
    }
}
