// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRNetwork
import HFRParsing
@testable import HFRClient

/// A forum in memory that serves the captured pages of the storage flows with other threads, names and texts in them, so that
/// `MPStorageSync` runs over the real transport and parsers: list `R13a` with rows copied from `R1203a` row 47, thread page
/// `R60a`, edit form `R60b`, write answer `W15`. The rows and forms of a message sent to another member are built, not
/// captured (#1260).
actor PagedMPStorageForum {
    struct Thread {
        var post: Int
        /// The interlocutor the MP list row names.
        var row: String
        /// The name in the form's « Destinataire » row; nil when the form has none, as `R43a`.
        var form: String?
        var text: String
        /// The replies its row counts.
        var replies = 0
        /// False: the list never shows it.
        var isListed = true
        /// HFR answers the request of its form with a page without a form (`RA5`).
        var refusesForm = false
    }

    /// The MP list, page by page.
    private var pages: [[Thread]]
    private(set) var requests: [HTTPRequest] = []
    /// The list page that cannot be reached.
    private var offlinePage: Int?
    /// The thread a creation makes, but for its text.
    private var created: Thread?

    init(_ pages: [Thread]...) { self.pages = pages }

    init(pages: [[Thread]]) { self.pages = pages }

    /// The list as it is from now on.
    func show(_ pages: [Thread]...) { self.pages = pages }

    func cutOff(page: Int?) { offlinePage = page }

    /// What the next creation makes.
    func willCreate(_ thread: Thread) { created = thread }

    var listReads: Int { requests.count { $0.url.path() == "/forum1.php" } }

    var reads: [String] { requests.map(\.url.absoluteString) }
    var writes: [HTTPRequest] { requests.filter { $0.method == .post } }

    func text(of post: Int) -> String? { pages.joined().first { $0.post == post }?.text }

    func forget() { requests = [] }

    /// How many requests named thread `post` in their URL.
    func opened(_ post: Int) -> Int { requests.count { $0.url.query()?.contains("post=\(post)&") == true } }

    func answer(_ request: HTTPRequest) throws -> HTTPResponse {
        requests.append(request)
        let items = URLComponents(url: request.url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func number(_ name: String) -> Int? { items.first { $0.name == name }?.value.flatMap { Int($0) } }
        let body: String
        switch request.url.path() {
        case "/forum1.php":
            if let offlinePage, number("page") ?? 1 == offlinePage { throw NetworkError.offline }
            body = try list(number("page") ?? 1)
        case "/forum2.php":
            body = try Self.renumbered(Capture.page("R60a-mpstorage-thread-first-post"), as: number("post") ?? 0)
        case "/message.php":
            body = try number("post").map(form(of:)) ?? Capture.page("R45b-new-mp-form")
        case "/bddpost.php":
            try create(request)
            body = try Capture.page("W10-mp-create-crlf-success")
        case "/bdd.php":
            try store(request)
            body = try Capture.page("W15-mp-edit-success")
        default:
            throw Capture.Missing(name: request.url.path())
        }
        return HTTPResponse(
            statusCode: 200, headers: ["Content-Type": "text/html; charset=utf-8"], url: request.url, body: Data(body.utf8)
        )
    }

    private func create(_ request: HTTPRequest) throws {
        guard var thread = created else { throw Capture.Missing(name: "created thread") }
        let fields = PostingHarness.pairs(of: request.body.flatMap { String(bytes: $0, encoding: .utf8) } ?? "")
        thread.text = fields.first { $0.name == "content_form" }?.value ?? ""
        pages[0].insert(thread, at: 0)
    }

    private func store(_ request: HTTPRequest) throws {
        let fields = PostingHarness.pairs(of: request.body.flatMap { String(bytes: $0, encoding: .utf8) } ?? "")
        let post = fields.first { $0.name == "post" }.flatMap { Int($0.value) }
        for page in pages.indices {
            for index in pages[page].indices where pages[page][index].post == post {
                pages[page][index].text = fields.first { $0.name == "content_form" }?.value ?? ""
            }
        }
    }

    private func list(_ number: Int) throws -> String {
        let source = try Capture.page("R1203a-mp-list-foreign-storage-row-unread")
        guard
            let link = source.range(of: "title=\"Sujet n°\(MPStorageCapture.post)\""),
            let start = source.range(of: "<tr class=\"sujet", options: .backwards, range: source.startIndex..<link.lowerBound),
            let end = source.range(of: "</tr>", range: link.upperBound..<source.endIndex)
        else { throw Capture.Missing(name: "R1203a row 47") }
        let row = String(source[start.lowerBound..<end.upperBound])
        let rows = pages[number - 1].filter(\.isListed).map { thread in
            row.replacing(String(MPStorageCapture.post), with: String(thread.post)).replacing("user107", with: thread.row)
                .replacing("<td class=\"sujetCase7\">0</td>", with: "<td class=\"sujetCase7\">\(thread.replies)</td>")
        }
        var page = try Capture.page("R13a-mp-list")
        guard let first = page.range(of: "<tr class=\"sujet") else { throw Capture.Missing(name: "R13a row") }
        page.insert(contentsOf: rows.joined(), at: first.lowerBound)
        let next = "<a href=\"/forum1.php?config=hfr.inc&amp;cat=prive&amp;page=\(number + 1)\" class=\"cHeader\">Page Suivante</a>"
        return page
            .replacing("<b>1</b></div><div class=\"pagepresuiv\">", with: "<b>\(number)</b></div><div class=\"pagepresuiv\">"
                + (number < pages.count ? next : ""))
    }

    private func form(of post: Int) throws -> String {
        guard let thread = pages.joined().first(where: { $0.post == post }) else { throw Capture.Missing(name: "thread \(post)") }
        if thread.refusesForm { return try Capture.page("RA5-mp-thread-after-delete-owner") }
        return Self.renumbered(try MPStorageCapture.editFormPage(holding: thread.text, recipient: thread.form), as: post)
    }

    /// The page as thread `post` would have it, its obfuscated links included (the toolbar's edit link is one).
    private static func renumbered(_ page: String, as post: Int) -> String {
        page.replacing(/md_noclass_cryptlink[0-9A-F]+/) { match in
            let link = ObfuscatedURL.decode(classAttribute: String(match.output)) ?? ""
            return ObfuscatedURL.encode(
                link.replacing(String(MPStorageCapture.post), with: String(post)), prefix: .noClass
            )
        }
        .replacing(String(MPStorageCapture.post), with: String(post))
    }
}

/// `LiveMPStorageRemote` over the forum in memory instead of an account's session.
struct PagedMPStorageRemote: MPStorageRemote {
    private let transport = MPStorageTransport()
    private let session: ScriptedPostingSession

    init(_ forum: PagedMPStorageForum) {
        session = ScriptedPostingSession { request async throws(NetworkError) in
            do {
                return try await forum.answer(request)
            } catch let error as NetworkError {
                throw error
            } catch {
                throw .unscripted
            }
        }
    }

    func findThread() async throws(MPStorageTransportError) -> Int? { try await transport.findThread(through: session) }

    func searchThread() async -> MPStorageSearchResult { await transport.searchThread(through: session) }

    func read(post: Int) async throws(MPStorageTransportError) -> MPStorageSnapshot {
        try await transport.read(post: post, through: session)
    }

    func save(
        _ ours: MPStorageDocument, base: MPStorageDocument?, at location: MPStorageLocation, stamp: MPStorageStamp
    ) async throws(MPStorageTransportError) -> MPStorageSaveResult {
        try await transport.save(ours, base: base, at: location, stamp: stamp, through: session)
    }

    func create(stamp: MPStorageStamp) async throws(MPStorageTransportError) -> MPStorageCreation {
        try await transport.create(stamp: stamp, through: session)
    }

    func createAfterFreshSearch(stamp: MPStorageStamp) async throws(MPStorageTransportError) -> MPStorageCreation {
        try await transport.create(stamp: stamp, searching: false, through: session)
    }
}
