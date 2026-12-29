// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
// Logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn

import HFRModels
import SwiftSoup

/// Finds the MPStorage thread on the private messages list and reads the JSON document of its first message.
///
/// Port of the parsing half of `MPStorage.m` at `2440d79`: `findStorageMPFromPage:` (`:692-736`) and `parseMPStorage:`
/// (`:835-903`). The page walk, the GET URLs and the writes are LOT-052's; differences from legacy are in
/// `docs/lots/LOT-038-mpstorage-page.md`.
public enum MPStoragePageParser {
    /// Looks for the storage thread on one page of the private messages list.
    /// - Parameters:
    ///   - html: The page as served.
    ///   - pageURL: The URL the page was served from, as for `PrivateMessageListParser.parse`.
    ///   - account: The account's key (`md_user` as stored), so its thread is found even when the row does not name
    ///     `recipient`. Nil when unknown: only the rows naming `recipient` are candidates, so a thread whose row shows
    ///     another name is not found, and the caller may offer to create a second one.
    ///   - recipient: The member storage threads are sent to.
    /// - Throws: `PrivateMessageListParser`'s failures (login wall, maintenance, not the MP list).
    public static func findThread(
        in html: String, pageURL: String, account: String?, recipient: String = MPStorageDocument.recipient
    ) throws(ListPageFailure) -> MPStorageThreadSearch {
        let (page, rows) = try PrivateMessageListParser.parseRows(html, pageURL: pageURL)
        // Legacy takes the first row with the subject (`:710-724`). Another member can send an MP with it (#1200 P1), and
        // opening that one marks it read (#739), so only the rows that may be the account's are returned, in order. A row
        // without a readable `post` is skipped, as legacy's loop did.
        let candidates = zip(page.threads, rows)
            .filter { thread, row in
                isStorageSubject(thread.summary.title) && mayBeAccountThread(
                    thread, repliesCount: TopicListRowParser.repliesCount(of: row.element), account: account, recipient: recipient
                )
            }
            .compactMap { thread, _ in
                thread.summary.topicID.map { (post: $0.topic, namesRecipient: thread.isOneToOne(with: recipient)) }
            }
        let namingOthers = page.threads.filter {
            isStorageSubject($0.summary.title) && $0.namesAnyone && !$0.isOneToOne(with: recipient)
        }
        return MPStorageThreadSearch(
            candidates: candidates.map(\.post), namingRecipient: Set(candidates.filter(\.namesRecipient).map(\.post)),
            namingOthers: Set(namingOthers.compactMap(\.summary.topicID?.topic)), navigation: page.navigation
        )
    }

    /// Whether a storage-subject row may be opened as the account's thread: it names `recipient` as its only interlocutor, or
    /// its only message (no reply) is the account's own, which holds whatever name the row shows for the recipient. Another
    /// member's row has neither sign (`R1203a` row 1: interlocutor and last author are its sender). The second sign allows
    /// opening the thread, no more: the account's own message to another member has it too (#1260).
    ///
    /// The last author must not be an interlocutor either: how `md_user` writes some pseudos is not captured, and a member
    /// whose pseudo equals one of the forms read from it (`C` for `C++`) would pass for the account. A group row lists the
    /// account among its members (`R123a`, `R610e`), so it never has the second sign: the storage thread is not a group.
    /// - Parameter repliesCount: The count the row gives, nil when it gives none (`summary.repliesCount` says 0 then).
    static func mayBeAccountThread(
        _ thread: PrivateMessageThread, repliesCount: Int?, account: String?, recipient: String
    ) -> Bool {
        if thread.isOneToOne(with: recipient) { return true }
        guard repliesCount == 0, let account, let author = thread.summary.lastPost?.author else { return false }
        let authorKey = HFRText.pseudoComparisonKey(author)
        return !authorKey.isEmpty
            && !thread.interlocutors.map(HFRText.pseudoComparisonKey).contains(authorKey)
            && HFRText.accountKeyForms(of: account).map(HFRText.pseudoComparisonKey).contains(authorKey)
    }

    /// Reads the storage thread's first page: the first message's `numreponse` and its JSON document.
    /// - Throws: `MPStoragePageError`; the "not addressed" notice is a result, not an error.
    public static func readDocument(in html: String) throws(MPStoragePageError) -> MPStorageThreadPage {
        guard case .message(let first) = try firstMessage(in: html) else { return .notAddressed }
        // Legacy reads the first `<p>` of the message cell (`:882`); the content element holds the same one.
        guard let paragraph = try? first.content.getElementsByTag("p").first() else { throw .missingParagraph }
        // The page prints U+00A0 where HFR adds non-breaking spaces; legacy removed them all (`:883`).
        let text = paragraph.rawText.replacing("\u{00A0}", with: "")
        do {
            let decoded = try MPStorageCodec.decode(text)
            return .storage(MPStorageMessage(numreponse: first.block.numreponse, text: text, document: decoded))
        } catch {
            throw .invalidDocument
        }
    }

    /// Locates the storage message on the thread's first page without reading its text: its `numreponse` and the edit
    /// link of its toolbar (LOT-031). For a writer that reads the document from the edit form (LOT-052), so a document
    /// HFR renders differently from its stored text still has a location.
    /// - Throws: the `MPStoragePageError` cases of `readDocument` before the paragraph (`unreadablePage`, `noMessage`,
    ///   `notFirstPage`, `notStorageThread`); the "not addressed" notice is a result.
    public static func locateMessage(in html: String) throws(MPStoragePageError) -> MPStorageMessageLocation {
        guard case .message(let first) = try firstMessage(in: html) else { return .notAddressed }
        let actions = MessageActionsParser.actions(of: first)
        return .message(numreponse: first.block.numreponse, editURL: actions.editURL)
    }

    private enum FirstMessage {
        case message(ExtractedMessageBlock)
        case notAddressed
    }

    /// The checks both readers share: a page of messages, its first block not a continuation, the storage subject.
    private static func firstMessage(in html: String) throws(MPStoragePageError) -> FirstMessage {
        let document: Document
        let blocks: [ExtractedMessageBlock]
        do throws(ParsingError) {
            document = try HTMLDocumentLoader.document(from: html)
            let extraction = try MessageBlockParser.extraction(from: document)
            // The document is the thread's first message, and it is edited in place: when that block cannot be read, the
            // next one must never pass for it (#1186).
            if let failure = extraction.leadingFailure { throw failure }
            blocks = extraction.blocks
        } catch {
            throw .unreadablePage(error)
        }
        guard let body = document.body() else { throw .unreadablePage(.malformedDocument) }
        guard let first = blocks.first else {
            // Legacy searched the whole page for "destiné" (`:837`); only a page without messages is read that way here,
            // so a stored text holding the word cannot pass for the notice.
            let notice = body.firstDescendant(matching: .classToken("hop"))?.rawText ?? ""
            if notice.contains(notAddressedWord) { return .notAddressed }
            throw .noMessage
        }
        guard !first.block.isContinuation else { throw .notFirstPage }
        // Legacy trusted the cached `post` (`:878`); the subject check keeps another thread's message from being read
        // as the document, and later edited in its place.
        guard TopicPageMetadataParser.title(in: body) == MPStorageDocument.subject else { throw .notStorageThread }
        return .message(first)
    }

    /// Word of HFR's "Ce message ne vous est pas destiné, désolé" notice (`RA5`), the one legacy looks for.
    static let notAddressedWord = "destiné"

    /// Whether a list row carries the MPStorage subject: a candidate for the account's thread, not proof (#1200 P1).
    ///
    /// Legacy compares the whole title cell with the subject, with or without the `[non lu] ` prefix (`:713`);
    /// `PrivateMessageListParser` already removes the prefix when HFR prints it as its marker.
    public static func isStorageSubject(_ title: String) -> Bool {
        title == MPStorageDocument.subject || title == "[non lu] \(MPStorageDocument.subject)"
    }
}

extension PrivateMessageListPage {
    /// The page as the member should see it: without the account's MPStorage thread, a technical store and not a conversation
    /// (#1074).
    ///
    /// A subject alone proves nothing, since any member can send an MP with it (#1200 P1). A storage-subject row is removed
    /// when it is the thread the storage sync located (`storagePost`, whose first message is the account's own), or a
    /// one-to-one thread with the storage recipient: the account's storage threads are MPs to `recipient`, and their row
    /// names it as the interlocutor (`R13u1`, `R13u1b`, `R333b` rows 1 and 16, under the files' alias; HFR-PROTOCOL §6c
    /// LOT-038), so they stay hidden before the sync located one. Another member's MP with the subject names that member
    /// and stays visible, so it can be read, answered or deleted. Display and unread counts use this; the storage flows
    /// parse the list themselves.
    public func hidingStorageThread(
        post storagePost: Int?, recipient: String = MPStorageDocument.recipient
    ) -> PrivateMessageListPage {
        var page = self
        page.threads.removeAll { thread in
            guard MPStoragePageParser.isStorageSubject(thread.summary.title) else { return false }
            if let storagePost, thread.summary.topicID?.topic == storagePost { return true }
            return thread.isOneToOne(with: recipient)
        }
        return page
    }
}

extension PrivateMessageThread {
    /// Whether the row says who the thread is with: at least one readable pseudo, or a group.
    fileprivate var namesAnyone: Bool {
        isGroup || interlocutors.contains { !HFRText.pseudoComparisonKey($0).isEmpty }
    }

    /// Whether `pseudo` is the row's only interlocutor.
    fileprivate func isOneToOne(with pseudo: String) -> Bool {
        !isGroup && interlocutors.map(HFRText.pseudoComparisonKey) == [HFRText.pseudoComparisonKey(pseudo)]
    }
}
