// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
@testable import SwiftHFR
import Testing

/// #1034: Réglages › Rédaction holds « Ouvrir en plein écran par défaut » (`ComposerFullScreenRow`), after « Sujets »; Réglages ›
/// Expérimental no longer lists « Composer moderne ». Read from the source of the form, whose rows are built from models and cannot
/// be listed without a hosted view.
@MainActor
struct SettingsComposerSectionSourceTests {
    private static func source() throws -> String {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "SwiftHFR/Settings/SettingsView.swift")
        return try String(contentsOf: url, encoding: .utf8)
    }

    @Test func theComposerSectionHoldsTheFullScreenRowAfterTopics() throws {
        let text = try Self.source()
        let topics = try #require(text.range(of: "ThemedSection(\"Sujets\")")).lowerBound
        let composer = try #require(text.range(of: "ThemedSection(\"Rédaction\")"), "no section « Rédaction »")
        #expect(topics < composer.lowerBound, "« Rédaction » comes after « Sujets »")
        let rest = text[composer.upperBound...]
        let end = rest.range(of: "ThemedSection(")?.lowerBound ?? rest.endIndex
        #expect(rest[..<end].contains("ComposerFullScreenRow(general: general)"))
        // francoisgn/ios-app_swift_HFR#1171: the erase of the upload history left Expérimental with its option.
        #expect(rest[..<end].contains("UploadHistoryEraseButton()"))
    }

    @Test func theRowSaysWhatItDoes() {
        #expect(ComposerFullScreenRow.title == "Ouvrir en plein écran par défaut")
        #expect(!ComposerFullScreenRow.infoLabel.isEmpty)
        #expect(ComposerFullScreenRow.explanation.contains { $0.hasPrefix("Activé") })
        #expect(ComposerFullScreenRow.explanation.contains { $0.hasPrefix("Désactivé") })
    }

    @Test func experimentalNoLongerListsTheComposer() {
        #expect(!ExperimentalFeature.allCases.map(\.title).contains("Composer moderne"))
    }
}
