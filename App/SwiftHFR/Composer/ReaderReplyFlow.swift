// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
// UI and logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn

import HFRModels
import SwiftUI

// Port of HFRswift/Swift/MessagesView.swift (MessagesView: reply action, composer sheet) and HFRswift/Swift/AnswerView.swift
// (AnswerView, "Répondre" title) @ 2440d79. Differences: HFR's own confirmation shown above the page; on an iPhone the composer is a
// bar docked at the bottom of the page instead of legacy's full-screen cover (#853, `ComposerPlacement`, GAP-653; the cover, kept
// behind a switch by #855, is gone since #1034).
/// The reader's reply entry (LOT-084): the composer (`ReaderComposerPresenter`), and HFR's confirmation above the page once a reply
/// is confirmed.
/// The "Répondre" button is in the reader's bottom bar (`ReaderPageControls`, LOT-186), as legacy's was.
struct ReaderReplyFlow: ViewModifier {
    let model: TopicReaderModel
    /// The current account's composer; nil when logged out.
    let composer: ComposerServices?
    @State private var reply: ReplyComposerModel?

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .top) {
                if model.error == nil, let confirmation = model.replyConfirmation {
                    ConfirmationBanner(text: confirmation, surface: .glass, close: model.clearReplyConfirmation)
                }
            }
            .task(id: model.replyConfirmation) {
                guard model.replyConfirmation != nil else { return }
                ReaderAccessibility.announce(model.replyConfirmation)
                // The model clears it after `ConfirmationAutoDismiss.delay`, whatever happens to this view meanwhile (#864).
            }
            // The reply button and every quote ask the reader; it hands over once, to the sheet that is not open yet.
            .onChange(of: model.pendingReply) { _, request in
                guard request != nil, let taken = model.takePendingReply() else { return }
                guard reply == nil else { return } // a composer is open: the request was a double tap
                guard let composer, let target = model.replyTarget else {
                    // The answer form went away while the quote was fetched: say so instead of dropping the quote silently.
                    model.showMenuFeedback("Réponse indisponible : la page a changé, réessaie.")
                    return
                }
                reply = ReplyComposerModel(target: target, services: composer, quote: taken.quote)
            }
            // `ReaderComposerPresenter` docks the composer on the keyboard on an iPhone (#853), a sheet on an iPad.
            .modifier(ReaderComposerPresenter(composer: $reply) { _, reason in
                Task { await model.composerDidClose(reason) }
            })
            // The page under the composer scrolls but ignores its taps while it is open (#653). `initial`: a view rebuilt over a
            // kept model (a fold or unfold swaps the roots) starts with no composer, and must free the slot the old one held.
            .onChange(of: reply != nil, initial: true) { _, isOpen in model.composer(.reply, isOpen: isOpen) }
    }
}
