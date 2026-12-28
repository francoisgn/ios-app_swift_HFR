// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import UIKit

/// « Copier le lien », written once (#1547, family W of #836): one pasteboard form (the address as a string), one sentence. The
/// caller shows the sentence through its own notice, which announces itself to VoiceOver (reader toast, viewer banner, menu feedback).
enum LinkClipboard {
    /// What the user is told after a copy.
    static let confirmation = "Lien copié"

    /// Puts `url` on `pasteboard` as a string and returns the sentence to show.
    @MainActor @discardableResult
    static func copy(_ url: URL, to pasteboard: UIPasteboard = .general) -> String {
        pasteboard.string = url.absoluteString
        return confirmation
    }

    /// Puts a text that carries a link on `pasteboard` (« Signaler » of an Alerte Qualitay, #1123).
    @MainActor
    static func copy(text: String, to pasteboard: UIPasteboard = .general) { pasteboard.string = text }
}
