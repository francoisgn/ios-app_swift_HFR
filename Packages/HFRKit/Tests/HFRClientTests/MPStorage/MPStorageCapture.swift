// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRNetwork
@testable import HFRClient

/// The captured pages of the storage flows, at the URLs they were captured from.
enum MPStorageCapture {
    static let post = 3_157_083
    static let numreponse = 1_980_164_061

    /// The MP list page `id` (`R13a` without the thread, `R13u1` with it; `R333a` page 1 without it, `R333b` page 2 with it;
    /// `R1203a` with it, after another member's thread with the storage subject).
    static func list(_ id: String) throws -> Result<HTTPResponse, NetworkError> {
        let files = [
            "R13a": "R13a-mp-list", "R13u1": "R13u1-mp-list-recipient-unread",
            "R333a": "R333a-mp-list-p1-storage-pushed-to-p2", "R333b": "R333b-mp-list-p2-storage-row-first",
            "R1203a": "R1203a-mp-list-foreign-storage-row-unread"
        ]
        // The names the anonymizer gave the storage recipient in the files that hold the thread (MPStorageCandidateTests).
        let aliases = ["R13u1": "user117", "R333b": "user3", "R1203a": "user107"]
        guard let file = files[id] else { throw Capture.Missing(name: id) }
        var page = try Capture.page(file)
        if let alias = aliases[id] {
            page = page.replacing("class=\"Tableau\">\(alias)</a>", with: "class=\"Tableau\">\(MPStorageDocument.recipient)</a>")
        }
        return .success(HTTPResponse(
            statusCode: 200, headers: ["Content-Type": "text/html; charset=utf-8"],
            url: PostingCapture.url(try Capture.meta(id).url), body: Data(page.utf8)
        ))
    }

    /// The storage thread's first page (`R60a`).
    static func threadPage() throws -> Result<HTTPResponse, NetworkError> {
        .success(try Capture.response("R60a-mpstorage-thread-first-post", url: PostingCapture.url(try Capture.meta("R60a").url)))
    }

    /// The thread with the storage subject that user2 started and sent to the account (#1203).
    static let foreignPost = 3_209_728

    /// That thread's first page as the account sees it, at the URL the search GETs (`R1203b`): user2's message, no edit link.
    static func foreignThreadPage() throws -> Result<HTTPResponse, NetworkError> {
        .success(try Capture.response(
            "R1203b-mp-thread-foreign-storage-subject-first-page", url: PostingCapture.url(try Capture.meta("R1203b").url)
        ))
    }

    /// The first message's edit form (`R60b`), holding `text` instead of the captured document when given.
    ///
    /// The replaced text stands for what HFR stores after an edit: the text as sent, byte for byte (`R43a`, X11).
    static func editForm(
        holding text: String? = nil, recipient: String? = MPStorageDocument.recipient
    ) throws -> Result<HTTPResponse, NetworkError> {
        .success(
            HTTPResponse(
                statusCode: 200, headers: ["Content-Type": "text/html; charset=utf-8"],
                url: try editURL(), body: Data(try editFormPage(holding: text, recipient: recipient).utf8)
            )
        )
    }

    /// `R60b` with `recipient` in its « Destinataire » row, which the anonymizer aliased `user3`; without the row when nil, as
    /// the forms of the other account (`R43a`, `R95c`).
    static func editFormPage(holding text: String? = nil, recipient: String?) throws -> String {
        var page = try Capture.page("R60b-mpstorage-edit-form-first-post")
        let row = /<tr class="reponse">\s*<th class="repCase1">Destinataire<\/th>\s*<td[^>]*><span[^>]*>user3<\/span>\s*<\/td>\s*<\/tr>/
        guard let match = page.firstMatch(of: row) else { throw Capture.Missing(name: "R60b recipient row") }
        page.replaceSubrange(match.range, with: recipient.map { match.output.replacing("user3", with: $0) } ?? "")
        if let text {
            let pattern = /(<textarea[^>]*name="content_form"[^>]*>)[^<]*(<\/textarea>)/
            page = page.replacing(pattern) { match in "\(match.1)\(escaped(text))\(match.2)" }
        }
        return page
    }

    /// The URL `R60b` was captured from.
    static func editURL() throws -> URL {
        PostingCapture.url(try Capture.meta("R60b").url)
    }

    /// The document `R60b` holds, as the LOT-004 oracle read it.
    static let storedText = """
        {"data":[{"version":"0.1","blacklist":{"list":[],"sourceName":"iOS","lastUpdate":1745779603553},\
        "mpFlags":{"list":[],"sourceName":"iOS","lastUpdate":1745779603553},\
        "bookmarks":{"list":[],"sourceName":"iOS","lastUpdate":1745779603553},\
        "sourceName":"iOS","lastUpdate":1745779603553}],"sourceName":"iOS","lastUpdate":1745779603553}
        """

    /// A page answered with `status` and no body, at `url`.
    static func status(_ status: Int, url: URL) -> Result<HTTPResponse, NetworkError> {
        .success(HTTPResponse(statusCode: status, headers: ["Location": "/"], url: url, body: Data()))
    }

    private static func escaped(_ text: String) -> String {
        text.replacing("&", with: "&amp;").replacing("<", with: "&lt;").replacing("\"", with: "&#034;")
    }
}

/// Runs one transport operation against scripted answers.
enum MPStorageHarness {
    struct Outcome<Value> {
        let result: Result<Value, MPStorageTransportError>
        let requests: [HTTPRequest]

        var error: MPStorageTransportError? {
            if case let .failure(error) = result { return error }
            return nil
        }
        var value: Value? { try? result.get() }
        var posts: [HTTPRequest] { requests.filter { $0.method == .post } }

        /// Name/value pairs of the only POST.
        var postFields: [(name: String, value: String)] {
            guard posts.count == 1, let body = posts[0].body.flatMap({ String(bytes: $0, encoding: .utf8) }) else { return [] }
            return PostingHarness.pairs(of: body)
        }

        func postField(_ name: String) -> String? {
            postFields.first { $0.name == name }?.value
        }
    }

    static func run<Value>(
        _ replies: [Result<HTTPResponse, NetworkError>],
        _ operation: (MPStorageTransport, ScriptedPostingSession) async throws(MPStorageTransportError) -> Value
    ) async -> Outcome<Value> {
        let session = ScriptedPostingSession(replies)
        let result: Result<Value, MPStorageTransportError>
        do throws(MPStorageTransportError) {
            result = .success(try await operation(MPStorageTransport(), session))
        } catch {
            result = .failure(error)
        }
        return Outcome(result: result, requests: await session.requests)
    }
}
