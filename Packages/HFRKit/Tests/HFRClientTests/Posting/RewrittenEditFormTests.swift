// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRNetwork
import HFRParsing
import Testing
@testable import HFRClient

/// #1174: the edit form behind the rewritten edit link of a topic without a sub-category, and the check that a form is the one of
/// the message to write to. The page is written from the decoded shape of the Mac capture (#1174), so that its values can be changed;
/// `sameFieldsAsTheCapture` holds it to the captured form (`R1174b`).
@Suite("Edit form of the message to write to")
struct RewrittenEditFormTests {
    private static let topic = TopicID(category: .forum(10), topic: 9_900_003)
    private static let post = 9_910_000_001
    private static let link = PostingCapture.url("https://forum.hardware.fr/hfr/Programmation/editer-9900003-9910000001-12.htm")

    /// The hidden fields of the decoded shape, in order, with made-up values; forum and category are `R83`'s (`Programmation`, 10).
    private static let hidden: [(String, String)] = [
        ("hash_check", "abc123"), ("subcat", "0"), ("parents", "9910000003"), ("post", "9900003"), ("stickold", "0"), ("new", "0"),
        ("cat", "10"), ("numreponse", "9910000001"), ("numrep", ""), ("page", "12"), ("verifrequet", "1100"), ("p", "1"),
        ("sondage", "0"), ("sond", "0"), ("cache", "cache"), ("owntopic", "0"), ("config", "hfr.inc"), ("sujet", "Titre")
    ]

    /// The form, with `changes` to its hidden values and `extra` markup inside it.
    private static func page(_ changes: [String: String] = [:], extra: String = "") -> Result<HTTPResponse, NetworkError> {
        let fields = hidden.map { "<input type=\"hidden\" name=\"\($0.0)\" value=\"\(changes[$0.0] ?? $0.1)\" />" }.joined()
        let html = """
            <html><body><form name="hop" id="hop" action="/bdd.php?config=hfr.inc" method="post">\(fields)\(extra)
            <input name="pseudo" value="user1" /><input type="password" name="password" value="" />
            <textarea name="content_form" id="content_form">Texte</textarea>
            <input class="checkbox" type="checkbox" value="1" name="delete" id="delete" /><label for="delete">Effacer ce message</label>
            </form></body></html>
            """
        return .success(HTTPResponse(
            statusCode: 200, headers: ["Content-Type": "text/html; charset=utf-8"], url: link, body: Data(html.utf8)
        ))
    }

    private static func load(
        _ page: Result<HTTPResponse, NetworkError>, post: Int = post, topic: TopicID = topic
    ) async -> (error: PostingError?, form: PostingForm?) {
        do {
            return (nil, try await PostingFlow().loadEditForm(
                at: link, of: post, in: topic, through: ScriptedPostingSession([page])
            ))
        } catch {
            return (error, nil)
        }
    }

    private func value(_ name: String, in body: String?) -> [String] {
        PostingHarness.pairs(of: body ?? "").filter { $0.name == name }.map(\.value)
    }

    @Test("Editing and deleting send the form's own fields to bdd.php, the message named by all three")
    func writesThroughTheForm() async throws {
        for deletes in [false, true] {
            let answer = try PostingCapture.answer(deletes ? "W32" : "W31")
            let session = ScriptedPostingSession([Self.page(), answer])
            let flow = PostingFlow()
            let form = try await flow.loadEditForm(at: Self.link, of: Self.post, in: Self.topic, through: session)
            #expect(form.canDelete && !form.deletesWholeTopic)
            _ = deletes ? try await flow.deleteLaterPost(Self.post, with: form) : try await flow.edit("Nouveau", with: form)
            let requests = await session.requests
            #expect(requests.map(\.method) == [.get, .post])
            #expect(requests.last?.url.absoluteString == "https://forum.hardware.fr/bdd.php?config=hfr.inc")
            let body = requests.last?.body.flatMap { String(bytes: $0, encoding: .utf8) }
            #expect(PostingHarness.pairs(of: body ?? "").prefix(Self.hidden.count).map(\.name) == Self.hidden.map(\.0))
            for (name, served) in Self.hidden { #expect(value(name, in: body) == [served], "\(name)") }
            #expect(value("content_form", in: body) == [deletes ? "Texte" : "Nouveau"])
            #expect(value("delete", in: body) == (deletes ? ["1"] : []))
        }
    }

    @Test("A form that names another message, topic or category is refused", arguments: [
        ("numreponse", "9910000002", "edit form of another message"),
        ("post", "9900004", "edit form of another topic"),
        ("cat", "13", "edit form of another topic")
    ])
    func refusesAnotherMessagesForm(field: String, served: String, reason: String) async {
        #expect(await Self.load(Self.page([field: served])).error == .unsupportedForm(reason: reason))
        // The right field first, then a second one of the same name: both would be sent.
        let second = "<input type=\"hidden\" name=\"\(field)\" value=\"\(served)\" />"
        #expect(await Self.load(Self.page(extra: second)).error == .unsupportedForm(reason: reason))
    }

    /// #1176 review, finding 1: `PostingBody` walks every control, not the inputs alone.
    @Test("A control of the same name beside the right hidden input is refused", arguments: ["cat", "post", "numreponse"], [
        "<select name=\"NAME\"><option value=\"1\" selected=\"selected\">x</option></select>",
        "<textarea name=\"NAME\">1</textarea>",
        "<input type=\"checkbox\" name=\"NAME\" value=\"1\" checked=\"checked\" />",
        "<input type=\"radio\" name=\"NAME\" value=\"1\" checked=\"checked\" />",
        "<input type=\"submit\" name=\"NAME\" value=\"1\" />"
    ])
    func refusesASecondControl(field: String, markup: String) async {
        let extra = markup.replacing("NAME", with: field)
        #expect(await Self.load(Self.page(extra: extra)).error == .unsupportedForm(reason: Self.reason(field)))
    }

    @Test("An input a browser would not send, disabled or an unchecked box, does not vouch for the message",
          arguments: ["cat", "post", "numreponse"], ["disabled=\"disabled\" type=\"hidden\"", "type=\"checkbox\""])
    func refusesAnUnsentField(field: String, attributes: String) async throws {
        let served = try Self.page().get()
        let html = try #require(String(bytes: served.body, encoding: .utf8))
        let edited = html.replacing("<input type=\"hidden\" name=\"\(field)\"", with: "<input \(attributes) name=\"\(field)\"")
        try #require(edited != html)
        let page = HTTPResponse(statusCode: 200, headers: served.headers, url: Self.link, body: Data(edited.utf8))
        #expect(await Self.load(.success(page)).error == .unsupportedForm(reason: Self.reason(field)))
    }

    private static func reason(_ field: String) -> String {
        field == "numreponse" ? "edit form of another message" : "edit form of another topic"
    }

    @Test("A form without the message's number is not an edit form")
    func refusesAnotherComposer() async {
        #expect(await Self.load(Self.page(["numreponse": ""])).error == .formMismatch(expected: .edit, actual: .reply))
    }

    @Test("R1174b: the form behind the edit link of R1174a sends the same hidden fields as the page written here, in the same order")
    func sameFieldsAsTheCapture() async throws {
        // The form is the capture of the link the page shows, fragment aside: `R1174b` alone would not tell that the two go together.
        let links = try MessageActionsParser.actions(in: Capture.page("R1174a-own-message-no-subcat")).compactMap(\.editURL)
        let link = try #require(links.first)
        let captured = try PostingCapture.pageURL("R1174b").absoluteString
        #expect(links.map(\.absoluteString) == [captured + "#formulaire"])
        let session = ScriptedPostingSession([try PostingCapture.form("R1174b"), try PostingCapture.answer("W31")])
        let flow = PostingFlow()
        let topic = TopicID(category: .forum(25), topic: 9_900_101)
        let form = try await flow.loadEditForm(at: link, of: 9_919_000_002, in: topic, through: session)
        #expect(form.canDelete && !form.deletesWholeTopic)
        _ = try await flow.edit("Nouveau", with: form)
        #expect(await session.requests.first?.url == link)
        let request = try #require(await session.requests.last)
        #expect(request.url.absoluteString == "https://forum.hardware.fr/bdd.php?config=hfr.inc")
        let body = request.body.flatMap { String(bytes: $0, encoding: .utf8) }
        #expect(PostingHarness.pairs(of: body ?? "").prefix(Self.hidden.count).map(\.name) == Self.hidden.map(\.0))
        #expect(value("subcat", in: body) == ["0"])
        #expect(value("numreponse", in: body) == ["9919000002"])
        #expect(value("delete", in: body).isEmpty)
    }

    @Test("The captured forms, public (R62a, R63b, R1174b) and private (R43b), are accepted for their own message", arguments: [
        ("R62a", TopicID(category: .forum(13), topic: 6510), 75_493_617),
        ("R63b", TopicID(category: .forum(6), topic: 9_900_001), 9_910_000_001),
        ("R1174b", TopicID(category: .forum(25), topic: 9_900_101), 9_919_000_002),
        ("R43b", TopicID(category: .privateMessages, topic: 3_207_033), 1_980_875_030)
    ])
    func acceptsTheCapturedForms(name: String, topic: TopicID, post: Int) async throws {
        let page = try PostingCapture.form(name)
        #expect(await Self.load(page, post: post, topic: topic).form?.postNumber == post)
        #expect(await Self.load(page, post: post + 1, topic: topic).error != nil)
    }
}
