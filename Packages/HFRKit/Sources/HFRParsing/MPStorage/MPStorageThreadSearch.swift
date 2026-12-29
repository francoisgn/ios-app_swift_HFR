// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRModels

/// What one page of the private messages list says about the MPStorage thread (LOT-038).
public struct MPStorageThreadSearch: Sendable, Hashable {
    /// Topic numbers (the `post=` of their links) of the rows titled with the storage subject that may be the account's, in
    /// list order.
    ///
    /// Any member can send an MP with that subject (#1200 P1): a row that shows no sign of being the account's is left out
    /// (#739), and a candidate is the storage thread only once its first message proves to be the account's (its edit link,
    /// `MPStorageTransport`).
    public var candidates: [Int]
    /// The candidates whose row names the storage recipient as its only interlocutor. The others are the account's own
    /// unanswered messages to someone the row names otherwise: the storage thread under another name, or a message to another
    /// member, which is never used as the storage (#1260). They need another proof (the edit form, `MPStorageTransport`).
    public var namingRecipient: Set<Int>
    /// Every storage-subject row that names someone else than the storage recipient, candidate or not: proof that the thread is
    /// not the storage (#1260). A row that names nobody proves nothing, and is in neither set.
    public var namingOthers: Set<Int>
    /// The page's pager. The caller walks on with `navigation.nextPath` while no candidate is the account's.
    public var navigation: PageNavigation

    /// Creates a search result.
    public init(candidates: [Int], namingRecipient: Set<Int> = [], namingOthers: Set<Int> = [], navigation: PageNavigation) {
        self.candidates = candidates
        self.namingRecipient = namingRecipient
        self.namingOthers = namingOthers
        self.navigation = navigation
    }
}
