// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
// Logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn

import Foundation
import HFRModels
import HFRNetwork
import HFRParsing

/// Finds, reads, creates and writes the account's MPStorage document, the JSON first message of a private thread whose
/// subject is `MPStorageDocument.subject` (LOT-052, audit D8; legacy `Classes/MPStorage.m` @ 2440d79).
///
/// Every request runs in the session of the account whose storage it is (legacy used the main account's cookies,
/// `MPStorage.m:696-698, 772-774`). The document is always read from the first message's edit form, which holds it byte
/// for byte (`R60b`, HFR-PROTOCOL §7 X8): the rendered page only locates the thread and the message. A write is a
/// three-way merge against the copy re-read just before it (LOT-062), posted through LOT-048's edit, then read back.
/// Nothing is cached here: the app keeps `MPStorageLocation.post` per account and the last snapshot as the next `base`.
public struct MPStorageTransport: Sendable {
    /// Pages of the MP list searched before giving up: past it the thread may exist, so nothing is created.
    public static let maximumListPages = 50

    /// Idle limit of the storage forms: legacy read them through ASIHTTPRequest at its 10 s default (`Classes/MPStorage.m:769-775`,
    /// `ASIHTTPRequest.m:53` @ 87fe0d1c), not the composer's 60 s (#1375).
    static let formTimeout = RequestTimeout.standard

    let posting = PostingFlow()

    /// Creates the transport.
    public init() {}

    /// The storage thread's id, searched page by page in the MP list (`MPStorage.m:692-736`); nil when the list ends
    /// without it.
    ///
    /// Any member can send an MP with the storage subject (#1200 P1), and opening it marks it read: only a row that names the
    /// storage recipient alone, or whose only message is the account's, is a candidate (#739). The thread is the first
    /// candidate whose first message carries the account's edit link and that is sent to the storage recipient: its row says
    /// so, or else its edit form (#1260); legacy took the first row. A candidate costs one GET of its first page (`R60a`), and
    /// one of its edit form (`R60b`) when its row names someone else.
    /// - Throws: `network`, `list`, `unexpectedPage`, `searchLimitReached`, a candidate's `threadPage`, and `posting` when its edit
    ///   form could not be fetched.
    public func findThread(in session: HFRSession) async throws(MPStorageTransportError) -> Int? {
        try await findThread(through: session)
    }

    /// `findThread`, with what the walk says of the threads it does not return (#1260).
    public func searchThread(in session: HFRSession) async -> MPStorageSearchResult {
        await searchThread(through: session)
    }

    /// Reads the document of thread `post`: its first page (`R60a`), then its first message's edit form (`R60b`).
    /// - Throws: `notAddressed` (stale `post`: find again), `otherRecipient` (another member's conversation: find again),
    ///   `threadPage`, `editLinkMissing`, `notStorageForm`, `invalidDocument` (`unprovenDocument` when the form names nobody),
    ///   `posting` (form load), `unexpectedPage`, `network`.
    public func read(post: Int, in session: HFRSession) async throws(MPStorageTransportError) -> MPStorageSnapshot {
        try await read(post: post, through: session)
    }

    /// Writes `ours` (the last read copy `base` plus local edits) merged with the copy stored now, when the merge
    /// changes it, then reads it back. `base` nil merges without history (LOT-062: divergent items keep the forum's).
    /// `location` must come from a thread `findThread` returned, or from a snapshot that `namesRecipient`: a form that names
    /// nobody cannot refuse another member's conversation (#1260). One that names someone else is refused here, before the POST.
    /// - Throws: `otherRecipient` and `document` (merge or write guards): nothing sent; `posting` (`.unconfirmed`: may be stored),
    ///   `notVerified` (confirmed, but the copy read back differs or could not be read), and the errors of reading the edit
    ///   form; a stale location (thread deleted) is `posting(.formUnavailable)`: find the thread again.
    public func save(
        _ ours: MPStorageDocument, base: MPStorageDocument?, at location: MPStorageLocation, stamp: MPStorageStamp,
        in session: HFRSession
    ) async throws(MPStorageTransportError) -> MPStorageSaveResult {
        try await save(ours, base: base, at: location, stamp: stamp, through: session)
    }

    /// Creates the storage thread with an empty document (legacy template, `MPStorage.m:738-767`), unless the MP list
    /// already has one, then reads it. Creating is a write the user agreed to (LOT-130 asks); a retry after an
    /// unconfirmed creation finds the thread instead of posting a second one.
    /// - Throws: the errors of `findThread`, `read` and posting, `recipientNotProven` (nothing posted: the search left a message of
    ///   the account out), and `notFoundAfterCreation`. An error of the search or
    ///   read after the confirmed POST means the thread exists: calling `create` again returns it as `.existing`.
    public func create(stamp: MPStorageStamp, in session: HFRSession) async throws(MPStorageTransportError) -> MPStorageCreation {
        try await create(stamp: stamp, searching: true, through: session)
    }

    /// `create(stamp:in:)`, with the search before the POST skipped when `searching` is false: the caller's own search found
    /// no thread seconds ago (#1395). The search after the POST always runs.
    public func create(
        stamp: MPStorageStamp, searching: Bool, in session: HFRSession
    ) async throws(MPStorageTransportError) -> MPStorageCreation {
        try await create(stamp: stamp, searching: searching, through: session)
    }
}

// MARK: - Steps

extension MPStorageTransport {
    func findThread(through session: any PostingSession) async throws(MPStorageTransportError) -> Int? {
        try await searchThread(through: session).found()
    }

    func searchThread(through session: any PostingSession) async -> MPStorageSearchResult {
        let first: HTTPRequest
        do throws(MPStorageTransportError) {
            first = try Self.endpoint { () throws(NetworkError) -> HTTPRequest in try HFREndpoint.privateMessages(page: 1) }
        } catch {
            return MPStorageSearchResult(failure: error)
        }
        let account = await session.userKey(now: Date())
        func fetch(_ url: URL) async throws(MPStorageTransportError) -> MPStorageThreadSearch {
            let response = try await Self.get(.get(url), through: session)
            guard ForumOrigin.isForumPage(response.url) else { throw .unexpectedPage }
            do throws(ListPageFailure) {
                return try MPStoragePageParser.findThread(
                    in: response.decodedText().text, pageURL: response.url.absoluteString, account: account
                )
            } catch {
                throw .list(error)
            }
        }
        func judge(_ post: Int, namesRecipient: Bool) async throws(MPStorageTransportError) -> Verdict {
            try await verdict(on: post, namesRecipient: namesRecipient, through: session)
        }
        return await Self.walk(from: first.url, maximumPages: Self.maximumListPages, fetch: fetch, verdict: judge)
    }

    /// What a candidate of the MP list is.
    enum Verdict: Equatable {
        /// The account's storage thread.
        case storage
        /// Not a message of the account.
        case foreign
        /// The account's message, and nothing shows that it is with the storage recipient.
        case unproven
        /// It could not be read: the search goes on, but cannot say that there is no storage thread.
        case unknown(MPStorageTransportError)
    }

    /// A failure on a row that names the storage recipient ends the search (thrown): it may be the thread, and "not found" would
    /// let the app create a second one. On another row it must not hide the thread further down (#1260).
    private func verdict(
        on post: Int, namesRecipient: Bool, through session: any PostingSession
    ) async throws(MPStorageTransportError) -> Verdict {
        do throws(MPStorageTransportError) {
            let location = try await locate(post: post, through: session)
            if namesRecipient { return .storage }
            // The account's own message, to someone the row does not call the storage recipient: only its form can tell
            // the storage thread from a message to another member. A form that names nobody leaves it out too (#1260).
            return Self.recipient(of: try await storageForm(at: location, through: session)) == .storage ? .storage : .unproven
        } catch .editLinkMissing, .notAddressed, .threadPage(.notStorageThread) {
            // A thread whose first message is not the account's, one the account no longer belongs to, or a thread
            // whose page title is not exactly the subject although its list row matched (`isStorageSubject` also
            // takes a `[non lu] ` prefix).
            return .foreign
        } catch {
            if namesRecipient { throw error }
            switch error {
            case .otherRecipient, .notStorageForm, .posting(.formUnavailable), .posting(.unsupportedForm), .posting(.missingAction):
                // HFR answered, and its answer does not name the storage recipient.
                return .unproven
            default:
                return .unknown(error)
            }
        }
    }

    /// Walks the MP list from `first`, following each page's `nextPath`, until a page shows a candidate that `verdict` calls the
    /// storage, or has no next page. Candidates are tried in list order. A next link off the forum, or a page number that does
    /// not grow, stops the walk: HFR's pager always moves on.
    static func walk(
        from first: URL,
        maximumPages: Int,
        fetch: (URL) async throws(MPStorageTransportError) -> MPStorageThreadSearch,
        verdict: (_ post: Int, _ namesRecipient: Bool) async throws(MPStorageTransportError) -> Verdict
    ) async -> MPStorageSearchResult {
        var result = MPStorageSearchResult()
        var unread: MPStorageTransportError?
        var url = first
        var previous = 0
        do throws(MPStorageTransportError) {
            for _ in 0..<maximumPages {
                let search = try await fetch(url)
                result.namingOthers.formUnion(search.namingOthers)
                for post in search.candidates {
                    switch try await verdict(post, search.namingRecipient.contains(post)) {
                    case .storage:
                        result.thread = post
                        return result
                    case .foreign: break
                    case .unproven: result.leftOwnMessageOut = true
                    case .unknown(let error): unread = unread ?? error
                    }
                }
                let navigation = search.navigation
                guard let path = navigation.nextPath else {
                    result.failure = unread
                    return result
                }
                guard
                    navigation.current > previous,
                    let next = HFREndpoint.absoluteURL(href: path), ForumOrigin.isForumPage(next)
                else { throw .unexpectedPage }
                previous = navigation.current
                url = next
            }
            throw .searchLimitReached(pages: maximumPages)
        } catch {
            result.failure = error
            return result
        }
    }

    func read(post: Int, through session: any PostingSession) async throws(MPStorageTransportError) -> MPStorageSnapshot {
        let location = try await locate(post: post, through: session)
        let form = try await storageForm(at: location, through: session)
        do throws(MPStorageTransportError) {
            return try Self.snapshot(of: form, at: location)
        } catch .invalidDocument where Self.recipient(of: form) != .storage {
            throw .unprovenDocument
        }
    }

    /// The storage message of thread `post`, from its first page: its `numreponse` and the account's edit link. A first
    /// message without that link is another member's (`RU1`, `R44`): `editLinkMissing`.
    func locate(post: Int, through session: any PostingSession) async throws(MPStorageTransportError) -> MPStorageLocation {
        let request = try Self.endpoint { () throws(NetworkError) -> HTTPRequest in try HFREndpoint.privateThreadFirstPage(post: post) }
        let response = try await Self.get(request, through: session)
        // Not followed: a redirect answer is somewhere else than the thread asked for.
        guard ForumOrigin.isForumPage(response.url), !(300..<400).contains(response.statusCode) else {
            throw .unexpectedPage
        }
        // Locate only: the document comes from the edit form, so a page HFR renders unlike the stored text still reads.
        let located: MPStorageMessageLocation
        do {
            located = try MPStoragePageParser.locateMessage(in: response.decodedText().text)
        } catch {
            throw .threadPage(error)
        }
        guard case .message(let numreponse, let link) = located else { throw .notAddressed }
        guard let editURL = link, Self.isEditLink(editURL, post: post, numreponse: numreponse) else { throw .editLinkMissing }
        return MPStorageLocation(post: post, numreponse: numreponse, editURL: editURL)
    }

    func save(
        _ ours: MPStorageDocument, base: MPStorageDocument?, at location: MPStorageLocation, stamp: MPStorageStamp,
        through session: any PostingSession
    ) async throws(MPStorageTransportError) -> MPStorageSaveResult {
        let (form, theirs) = try await storedCopy(at: location, through: session)
        let merged: MPStorageMergeResult
        do {
            merged = try MPStorageMerge.merge(base: base, ours: ours, theirs: theirs.document, stamp: stamp)
        } catch {
            throw Self.documentError(error)
        }
        guard merged.needsWrite else { return MPStorageSaveResult(snapshot: theirs, conflicts: merged.conflicts, wrote: false) }
        let text = try Self.encode(merged.document)
        do {
            _ = try await posting.edit(text, with: form)
        } catch {
            throw .posting(error)
        }
        let stored: MPStorageSnapshot
        do {
            stored = try await storedCopy(at: location, through: session).snapshot
        } catch {
            throw .notVerified(readBack: error)
        }
        guard stored.text == text else { throw .notVerified(readBack: nil) }
        return MPStorageSaveResult(snapshot: stored, conflicts: merged.conflicts, wrote: true)
    }

    func create(stamp: MPStorageStamp, searching: Bool = true, through session: any PostingSession)
        async throws(MPStorageTransportError) -> MPStorageCreation {
        if searching {
            let search = await searchThread(through: session)
            if let post = try search.found() { return .existing(try await read(post: post, through: session)) }
            guard !search.leftOwnMessageOut else { throw .recipientNotProven }
        }
        let text = try Self.encode(Self.emptyDocument(stamp: stamp))
        let request = try Self.endpoint { () throws(NetworkError) -> HTTPRequest in
            try HFREndpoint.newPrivateMessageForm(to: MPStorageDocument.recipient)
        }
        do {
            let form = try await posting.loadForm(
                at: request.url, through: session, timeout: Self.formTimeout
            )
            _ = try await posting.newPrivateMessage(
                to: MPStorageDocument.recipient, subject: MPStorageDocument.subject, text: text, with: form
            )
        } catch {
            throw .posting(error)
        }
        // HFR's answer names no thread (`W10`): the new thread is found like any other.
        guard let post = try await findThread(through: session) else { throw .notFoundAfterCreation }
        return .created(try await read(post: post, through: session))
    }

    /// The edit form at `location`, after checking it is the storage message's and does not name another recipient.
    func storageForm(
        at location: MPStorageLocation, through session: any PostingSession
    ) async throws(MPStorageTransportError) -> PostingForm {
        let form: PostingForm
        do {
            form = try await posting.loadForm(at: location.editURL, through: session, timeout: Self.formTimeout)
        } catch {
            throw .posting(error)
        }
        guard Self.isStorageForm(form, at: location) else { throw .notStorageForm }
        guard Self.recipient(of: form) != .other else { throw .otherRecipient }
        return form
    }

    /// The edit form at `location` and the document it holds.
    func storedCopy(
        at location: MPStorageLocation, through session: any PostingSession
    ) async throws(MPStorageTransportError) -> (form: PostingForm, snapshot: MPStorageSnapshot) {
        let form = try await storageForm(at: location, through: session)
        return (form, try Self.snapshot(of: form, at: location))
    }

    /// The document `form` holds.
    private static func snapshot(
        of form: PostingForm, at location: MPStorageLocation
    ) throws(MPStorageTransportError) -> MPStorageSnapshot {
        guard let text = form.form.textareaContent else { throw .notStorageForm }
        let document: MPStorageDocument
        do {
            document = try MPStorageCodec.decode(text)
        } catch {
            throw .invalidDocument
        }
        let namesRecipient = recipient(of: form) == .storage
        return MPStorageSnapshot(location: location, text: text, document: document, namesRecipient: namesRecipient)
    }
}
