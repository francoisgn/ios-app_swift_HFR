// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import Testing

/// #1029 (ADR 0017, stream C4): the theme gallery drops the note « Envie de proposer un thème ? … » and keeps the row
/// « Proposer un thème (docs/THEMES.md) », which opens THEMES.md. Read from the sources: the gallery is built from a catalogue
/// that a hosted view would need to render to be listed.
struct ThemeGalleryProposalSourceTests {
    private static let appSources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "SwiftHFR")

    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static func text(_ url: URL) throws -> String {
        try String(contentsOf: url, encoding: .utf8)
    }

    @Test func thePromptNoteIsGoneFromTheApp() throws {
        let enumerator = try #require(FileManager.default.enumerator(at: Self.appSources, includingPropertiesForKeys: nil))
        var offenders: [String] = []
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            let source = try Self.text(url)
            if source.contains("Envie de proposer") || source.contains("proposalNote") {
                offenders.append(url.lastPathComponent)
            }
        }
        #expect(offenders.isEmpty, "the « Envie de proposer un thème ? » note came back in \(offenders)")
    }

    @Test func theTHEMESRowStillOpensTheFile() throws {
        let gallery = try Self.text(Self.appSources.appending(path: "Settings/ThemeGallery.swift"))
        #expect(gallery.contains("Button(\"Proposer un thème (docs/THEMES.md)\")"), "the « Proposer un thème » row is gone")
        #expect(gallery.contains("ThemeProposalRow()"), "the gallery no longer draws the row")
        #expect(gallery.contains("/blob/dev-swift/docs/THEMES.md"), "the row no longer points at docs/THEMES.md")
        let themes = try Self.text(Self.repoRoot.appending(path: "docs/THEMES.md"))
        #expect(themes.contains("« Proposer un thème (docs/THEMES.md) » row"), "THEMES.md §1 lost the row")
        #expect(!themes.contains("Envie de proposer"), "THEMES.md §1 still describes the note")
    }
}
