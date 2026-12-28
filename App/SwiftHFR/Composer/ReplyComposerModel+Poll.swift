// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
// UI and logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn

import Foundation
import HFRClient
import HFRModels

// Port of HFRswift/Swift/MainWindow.swift:892 and HFRswift/Swift/MessagesView.swift:5434 (`offersPollConfiguration`) @ 87fe0d1c
// (GAP-099). Differences: not on a private thread's first post, whose form never holds the poll block (`R43a`).
extension ReplyComposerModel {
    /// The sheet shows the poll row: a new topic, or the edit of a public topic's first post (its title is editable).
    var showsPoll: Bool {
        if isNewTopic { return true }
        guard case .edit(let edit) = target, prefill?.subject != nil else { return false }
        return edit.topic.category != .privateMessages
    }

    /// The user saved the poll sheet: the poll goes out with the message, when the form allows one.
    func set(poll newDraft: PollDraft) {
        guard showsPoll, canEdit, poll.set(newDraft) else { return }
        clearErrorUnlessMayHavePosted()
    }

    /// "Retirer": the message goes out without a poll.
    func removePoll() {
        guard canEdit else { return }
        poll.remove()
        clearErrorUnlessMayHavePosted()
    }
}
