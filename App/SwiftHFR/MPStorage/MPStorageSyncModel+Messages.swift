// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors and the legacy authors in CREDITS.md

import HFRClient
import HFRModels

extension MPStorageSyncModel {
    /// The French message of a failure; never document text or pseudos.
    static func message(for error: MPStorageSyncError) -> String {
        switch error {
        case .storage, .unreadableCopy:
            "La copie locale du stockage MP est illisible."
        case .notLoaded:
            "Le stockage MP n'a pas encore été lu."
        // The forum's document has no entry this app reads (#1219): nothing the member wrote. For an edit, it was read just
        // before (`edit(_:_:)`).
        case .document(.noWritableEntry), .transport(.document(.noWritableEntry)):
            message(for: MPStorageTransportError.invalidDocument)
        case .document, .transport(.document):
            "Le stockage MP ne peut pas être écrit : caractère non pris en charge ou taille maximale atteinte."
        case .transport(let failure):
            message(for: failure)
        }
    }

    /// What an account that syncs reads after `message(for:)` while nothing proves its storage thread (#1260): its edits stay
    /// here, and how to end it. A message lifts the thread to page 1, from the site only: the app hides it from the MP list.
    static func wayOut(for error: MPStorageSyncError) -> String {
        switch error {
        case .transport(.searchLimitReached):
            " Tes changements restent sur cet appareil : envoie un message dans ce MP depuis le site, puis touche "
                + "« Resynchroniser » dans Réglages."
        case .transport(.recipientNotProven):
            " Tes changements restent sur cet appareil. « Resynchroniser », dans Réglages, relance la recherche."
        default:
            ""
        }
    }

    private static func message(for failure: MPStorageTransportError) -> String {
        switch failure {
        case .network:
            "Réseau indisponible : la synchronisation reprendra plus tard."
        case .searchLimitReached(let pages):
            "Le MP de stockage n'a pas été trouvé dans les \(pages) premières pages de MP."
        case .recipientNotProven:
            "Un de tes MP a le sujet du stockage sans être reconnu comme adressé à MultiMP : rien n'y est écrit, aucun autre n'est créé."
        case .invalidDocument, .unprovenDocument:
            "Le document du stockage MP sur le forum est illisible."
        case .posting(.unconfirmed), .notVerified:
            "Écriture non confirmée : elle sera vérifiée à la prochaine synchronisation."
        case .posting(.notLoggedIn), .list(.notAuthenticated):
            "Connecte-toi pour synchroniser le stockage MP."
        default:
            "La synchronisation du stockage MP a échoué."
        }
    }
}
