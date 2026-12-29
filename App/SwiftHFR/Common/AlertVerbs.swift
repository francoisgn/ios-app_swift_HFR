// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

/// The button titles of the confirmation alerts (#1151, HIG: a button names its action, never « Oui » / « Non »). Constants so a
/// test pins them; the alerts keep their roles (cancel, destructive) as before.
enum AlertVerbs {
    /// Dismisses the question, nothing happens.
    static let cancel = "Annuler"
    /// « Supprimer ce message ? » (destructive).
    static let deleteMessage = "Supprimer"
    /// « Alerter les modérateurs par email ? ».
    static let prepareModeratorMail = "Préparer l’email"
    /// « Signaler cette alerte ? » (#1123): opens the app's support page.
    static let openSupport = "Ouvrir l’assistance"
    /// « Revenir à l’icône précédente ? ».
    static let revertSeasonalIcon = "Revenir"
    /// The other answer to that question (cancel).
    static let keepIcon = "Garder"
    /// « Sans stockage MP » (destructive): no MP storage is created.
    static let skipMPStorage = "Ne pas créer"
    /// « Déconnecter le compte courant ? » (destructive, #430).
    static let logOut = "Déconnecter"
}
