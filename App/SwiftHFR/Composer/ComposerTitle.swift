// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

// HFR β's own wording (#944, operator 2026-12-13: no « as legacy » requirement; legacy's were « Répondre », « Éditer »,
// « MP à <pseudo> », « Nouv. MP », « Nouv. Sujet »).
import Foundation

/// The title of the composer's header, announced as the header by VoiceOver and drawn on an iPad's bar (#944): what the
/// member is doing, and for a private message to a known member whom to.
enum ComposerTitle {
    static let reply = "Répondre"
    static let edit = "Modifier"
    static let newTopic = "Nouveau sujet"
    static let newMessage = "Nouveau MP"

    /// The title for `target`. A quote is a reply (its target is the reply's), so it reads « Répondre ». A private message
    /// names the link's `dest`, trimmed (the title does not follow what is typed in the recipient field); with none it is a
    /// new one.
    static func title(for target: ComposerTarget) -> String {
        switch target {
        case .reply: reply
        case .edit: edit
        case .newTopic: newTopic
        case .newPrivateMessage(let message): privateMessage(to: message.recipient)
        }
    }

    /// « MP à <pseudo> », or « Nouveau MP » when nobody is named.
    static func privateMessage(to recipient: String) -> String {
        let name = recipient.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? newMessage : "MP à \(name)"
    }
}
