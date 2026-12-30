// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRNetwork
import HFRParsing

/// Why an MPStorage operation failed (LOT-052).
///
/// In `findThread`, `read` and `save`, every case but `posting(.unconfirmed)` and `notVerified` means nothing was
/// written. In `create`, any error thrown after HFR confirmed the new thread (the search and read that follow it, and
/// `notFoundAfterCreation`) leaves a thread on the forum: call `create` again, which searches before it posts.
/// No case carries the document text: it holds member pseudos.
public enum MPStorageTransportError: Error, Sendable, Equatable {
    /// A read request failed before any answer was read (offline, timeout, cancelled, HTTP refused by the session).
    case network(NetworkError)
    /// A page of the MP list could not be read (logged out, maintenance, another page).
    case list(ListPageFailure)
    /// No storage thread on the first `pages` pages of the MP list: whether one exists further is unknown, so the
    /// caller must not create one.
    case searchLimitReached(pages: Int)
    /// A page answered from another place than the one asked (a redirect, a pager link off the forum, a pager that
    /// does not move forward): nothing read from it is trusted.
    case unexpectedPage
    /// The thread page is not the storage thread's first page (LOT-038).
    case threadPage(MPStoragePageError)
    /// HFR says the thread is not for this account ("Ce message ne vous est pas destiné", `RA5`): the cached `post` is
    /// stale (deleted thread, another account's id). Find the thread again.
    case notAddressed
    /// The first message has no edit link of its own thread and message: it cannot be written. Another member's post
    /// carries none (`RU1`, `R44`), so a thread with the storage subject that another member sent is not the account's
    /// (#1200 P1): the search skips it, and a cached `post` that answers this is found again, like `notAddressed`.
    case editLinkMissing
    /// The first message is the account's own, but its edit form names someone else than the storage recipient: a message with
    /// the storage subject sent to another member, who would read what is written there (#1260). Nothing is written; a cached
    /// `post` that answers this is found again, like `notAddressed`.
    case otherRecipient
    /// The edit form is not the storage message's (another thread, message or subject, not an edit form).
    case notStorageForm
    /// Nothing shows that a message of the account with the storage subject is with the storage recipient: it is not written to,
    /// and no thread is created beside it (#1260).
    case recipientNotProven
    /// The stored text is not a readable document (invalid JSON, no `data`, a lone surrogate escape).
    case invalidDocument
    /// From `read`: as `invalidDocument`, in a thread whose form names nobody: it may be a message to another member (#1260).
    /// `MPStorageSync` never gives it: it says `invalidDocument`, or leaves the thread.
    case unprovenDocument
    /// The merged document cannot be written (no `0.1` entry, a non-BMP character, too large): nothing was sent. From
    /// `MPStorageSync`, `noWritableEntry` with no edit waiting too: the forum's document would have emptied the device (#1219).
    case document(MPStorageError)
    /// Loading a form or posting it failed; `.unconfirmed` means the write may have been stored.
    case posting(PostingError)
    /// HFR confirmed the new thread but the MP list does not show it.
    case notFoundAfterCreation
    /// HFR confirmed the write but the copy read back is not the text sent (`readBack` nil: a concurrent write, or HFR
    /// changed it), or could not be read (`readBack`: why). Save again: `save` re-reads the stored copy and merges.
    indirect case notVerified(readBack: MPStorageTransportError?)
}
