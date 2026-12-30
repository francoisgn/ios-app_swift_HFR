// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import Testing
@testable import HFRNetwork

struct ImageHostTableTests {
    private let table = ImageHostTable.standard

    private func url(_ text: String) throws -> URL { try #require(URL(string: text)) }

    /// The value of `T21`/`T23` (200 where `T20`/`T22` without it are 403) and of the real image `T31`/`T33`.
    @Test(arguments: [
        "https://reho.st/thumb/abc.png", "https://REHO.ST/x", "https://i.reho.st/x", "http://reho.st:8080/x", "https://reho.st./x"
    ])
    func rehostGetsTheForumReferer(_ text: String) throws {
        let request = try table.request(for: url(text))
        #expect(request.headers["Referer"] == "https://forum.hardware.fr/")
        #expect(request.method == .get)
        #expect(request.redirectPolicy == .doNotFollow)
        #expect(request.headers["Cookie"] == nil)
    }

    /// Recognition is by parsed host at a label boundary, never by a substring of the text (LESSONS 37).
    @Test(arguments: [
        "https://reho.st.evil.example/x", "https://notreho.st/x", "https://evil.example/reho.st/x",
        "https://evil.example/?u=reho.st", "https://user@evil.example/#reho.st", "https://i.imgur.com/a.png"
    ])
    func lookalikesGetNoReferer(_ text: String) throws {
        let request = try table.request(for: url(text))
        #expect(request.headers["Referer"] == nil)
        #expect(table.rule(for: try url(text))?.referer == nil)
    }

    @Test func refusesAURLThatIsNotAbsoluteHTTP() throws {
        for text in ["ftp://reho.st/x", "file:///etc/passwd", "/thumb/x.png", "https:///x"] {
            let candidate = try #require(URL(string: text))
            #expect(throws: NetworkError.self) { try table.request(for: candidate) }
        }
    }

    private struct CaptureMeta: Decodable {
        let url: String
        let status: Int
    }

    /// The meta of capture `id` (#301, 2026-11-02), read in place: a test bundle cannot read another one's resources.
    private func capture(_ id: String) throws -> CaptureMeta {
        let directory = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ImageHosts
            .deletingLastPathComponent() // HFRNetworkTests
            .deletingLastPathComponent() // Tests
            .appendingPathComponent("HFRParsingTests/Fixtures/captures", isDirectory: true)
        return try JSONDecoder().decode(CaptureMeta.self, from: Data(contentsOf: directory.appendingPathComponent(id + ".meta.json")))
    }

    /// `T11`: 443 refused; `T11h`: the same image served over `http`.
    @Test func theOnlyHTTPOnlyHostIsTheOneCapturedSo() throws {
        let refused = try capture("T11")
        let served = try capture("T11h")
        #expect(refused.status == 0)
        #expect(served.status == 200)
        #expect(table.rules.filter(\.observedHTTPOnly).map(\.host) == ["yelims.free.fr"])
        let image = try url(served.url)
        #expect(table.rule(for: image)?.observedHTTPOnly == true)
        // The table flags, it never rewrites the scheme.
        #expect(try table.request(for: image).url == image)
    }

    /// `T13`: `si1.photorapide.com` serves the image over `https`; `T14`: `www.camif.fr` answers over `https` (404, the file is gone).
    @Test(arguments: [("T13", 200), ("T14", 404)])
    func aHostThatAnsweredOverHTTPSHasNoRow(_ id: String, status: Int) throws {
        let answered = try capture(id)
        #expect(answered.status == status)
        #expect(try url(answered.url).scheme == "https")
        #expect(table.rule(for: try url(answered.url)) == nil, "\(answered.url)")
    }

    /// `T10`, `T12`, `T15`: the sampled host has no DNS answer, which says nothing about `http`: nothing is claimed.
    @Test(arguments: ["T10", "T12", "T15"])
    func aHostWithoutADNSAnswerIsNotClaimedHTTPOnly(_ id: String) throws {
        let unresolved = try capture(id)
        #expect(unresolved.status == 0)
        #expect(table.rule(for: try url(unresolved.url)) == nil, "\(unresolved.url)")
    }

    /// `T11` asked `yelims.free.fr` only: the other personal pages of `free.fr` (and look-alikes) are not claimed.
    @Test(arguments: [
        "http://panda2k3.free.fr/a.jpg", "http://free.fr/a.jpg", "http://fakeyelims.free.fr/a.jpg",
        "http://yelims.free.fr.evil.example/a.jpg", "https://i.imgur.com/a.png"
    ])
    func hostsNotAskedAreNotClaimed(_ text: String) throws {
        #expect(table.rule(for: try url(text)) == nil, "\(text)")
    }

    @Test func thumbnailsMapToFullImages() throws {
        // The three rewrites of legacy `normalizeImageViewerURL` (`MessagesView.swift:3298-3312` @ 2440d79).
        #expect(table.fullSizeURL(for: try url("https://reho.st/thumb/ab/cd.png")).absoluteString == "https://reho.st/ab/cd.png")
        #expect(table.fullSizeURL(for: try url("https://img3.super-h.fr/images/2024/01/pic.th.jpg")).absoluteString
                == "https://img3.super-h.fr/images/2024/01/pic.jpg")
        #expect(table.fullSizeURL(for: try url("https://rehost.diberie.com/Picture/Get/t/564784")).absoluteString
                == "https://rehost.diberie.com/Picture/Get/f/564784")
        // Query and fragment survive; anything else is left alone.
        #expect(table.fullSizeURL(for: try url("https://reho.st/thumb/a.png?x=1")).absoluteString == "https://reho.st/a.png?x=1")
        for text in ["https://reho.st/a.png", "https://img3.super-h.fr/other/pic.th.jpg", "https://evil.example/thumb/a.png"] {
            #expect(table.fullSizeURL(for: try url(text)).absoluteString == text)
        }
    }

    @Test func img3MediumAndThumbnailBothOpenTheFullImage() throws {
        // `.md.` shape: legacy upload history (`upload-history-after-corrupt-rewrite.json`), not yet captured (#917).
        let base = "https://img3.super-h.fr/images/2024/01/01/f0e1d2c3b4a5"
        #expect(table.fullSizeURL(for: try url("\(base).md.jpg")).absoluteString == "\(base).jpg")
        #expect(table.fullSizeURL(for: try url("\(base).th.jpg")).absoluteString == "\(base).jpg")
        #expect(table.fullSizeURL(for: try url("\(base).md.jpg?x=1")).absoluteString == "\(base).jpg?x=1")
        // Unchanged: the full image itself, a `.md.` outside `/images/`, another host, a marker in the directory part.
        for text in [
            "\(base).jpg", "https://img3.super-h.fr/other/pic.md.jpg", "https://img4.super-h.fr/images/a.md.jpg",
            "https://evil.example/images/a.md.jpg", "https://img3.super-h.fr/images/x.md.d/pic.jpg"
        ] {
            #expect(table.fullSizeURL(for: try url(text)).absoluteString == text, "\(text)")
        }
    }

    @Test func aRuleThatWouldBuildAnInvalidPathLeavesTheURLAlone() throws {
        let broken = ImageHostTable(rules: [
            ImageHostRule(host: "img.example", thumbnailRewrite: .pathPrefix(prefix: "/thumb/", replacement: "/100%/")),
            ImageHostRule(host: "marker.example", thumbnailRewrite: .fileNameMarkers(pathPrefix: "/i/", markers: ["2F"]))
        ])
        for text in ["https://img.example/thumb/a.png", "https://marker.example/i/a%2Fb.png"] {
            #expect(broken.fullSizeURL(for: try url(text)).absoluteString == text)
        }
    }

    @Test func nonUTF8PercentEscapesSurviveTheRewrite() throws {
        let rewritten = table.fullSizeURL(for: try url("https://reho.st/thumb/caf%E9.jpg"))
        #expect(rewritten.absoluteString == "https://reho.st/caf%E9.jpg")
    }

    @Test func extensionlessHostsAreListed() throws {
        for text in ["https://reho.st/abc", "https://img3.super-h.fr/images/x", "https://rehost.diberie.com/Picture/Get/f/1"] {
            #expect(table.servesExtensionlessImages(try url(text)), "\(text)")
        }
        #expect(!table.servesExtensionlessImages(try url("https://i.imgur.com/a")))
    }

    @Test func aRuleIsDataSoACaptureCanChangeIt() throws {
        let custom = ImageHostTable(rules: [ImageHostRule(host: "reho.st", referer: nil)])
        #expect(try custom.request(for: url("https://reho.st/x")).headers["Referer"] == nil)
        let refererWithSlash = ImageHostTable(rules: [ImageHostRule(host: "reho.st", referer: "https://forum.hardware.fr/")])
        #expect(try refererWithSlash.request(for: url("https://reho.st/x")).headers["Referer"] == "https://forum.hardware.fr/")
    }

    @Test func noRuleCarriesAKey() {
        // The table is public data and keyless by construction: the only key is `RehostConfiguration`'s.
        let mirror = Mirror(reflecting: ImageHostRule(host: "x.example"))
        #expect(!mirror.children.contains { ($0.label ?? "").lowercased().contains("key") })
    }
}
