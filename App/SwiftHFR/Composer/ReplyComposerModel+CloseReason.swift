// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRClient

// Outside the class body and its file to keep both under SwiftLint's `type_body_length` and `file_length`.
extension ReplyComposerModel {
    /// Why the sheet closes; the reader reacts to it.
    enum CloseReason: Equatable, Sendable {
        /// HFR confirmed the reply; the draft is gone.
        case sent(PostingResult)
        /// Closed with the text kept as the topic's draft.
        case keptDraft
        /// Closed with the draft deleted.
        case discardedDraft
        /// The write may have been posted (`unconfirmed`): the reader shows the topic's last page, the Messages list reloads;
        /// the draft is kept when the store accepts it (not after `closeWithoutSaving`).
        case checkTopic
        /// Closed while the draft store refused writes: nothing was written, a stored draft is left as it was.
        case closedWithoutSaving
    }

    /// A reply composer for `target`.
    convenience init(
        target: ReplyTarget, services: ComposerServices, autosaveDelay: Duration = .seconds(1), quote: ReplyQuote? = nil
    ) {
        self.init(composing: .reply(target), services: services, autosaveDelay: autosaveDelay, quote: quote)
    }
}
