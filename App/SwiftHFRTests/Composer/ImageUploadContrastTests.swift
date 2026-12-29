// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
@testable import SwiftHFR
import Testing

/// francoisgn/ios-app_swift_HFR#1171: the messages of the image panel read at 4.5:1 on every theme's card, and none is told by its
/// colour alone. The system orange and red the panel used measure 2.2:1 and 3.5:1 on a white card (Mac check of 2026-12-29).
struct ImageUploadContrastTests {
    private static func source(_ file: String) throws -> String {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "SwiftHFR/Composer/ImageUpload/\(file)")
        return try String(contentsOf: url, encoding: .utf8)
    }

    /// The warning of a limited retention and the upload error: a symbol, and text and symbol in the label colour.
    @Test(arguments: [
        ("UploaderV2Views.swift", "UploaderV2.retentionWarning, symbol: \"exclamationmark.triangle\""),
        ("ImageUploadView.swift", "message, symbol: \"exclamationmark.triangle.fill\"")
    ])
    func aWarningIsASymbolAndTextInTheLabelColour(file: String, content: String) throws {
        #expect(try Self.source(file).contains("StatusLabel(text: \(content), tint: Color.primary)"))
    }

    /// The system colours fail as text; « Expirée » takes the accessible error colour. (The lifetime bar's orange is a fill beside
    /// its own text.)
    @Test(arguments: ["UploaderV2Views.swift", "ImageUploadView.swift"])
    func noTextTakesTheSystemOrangeOrRed(file: String) throws {
        let text = try Self.source(file)
        for style in [".foregroundStyle(.orange)", ".foregroundStyle(.red)", "AnyShapeStyle(.red)"] {
            #expect(!text.contains(style), "\(file): \(style)")
        }
    }

    /// What those texts are drawn in, on the card and, with « Lignes denses », on the page: the system label and the error text of
    /// the appearance each variant shows in.
    @Test func theirColoursHoldOnEveryThemesCard() throws {
        let themes = ThemeCatalog.bundled.themes
        #expect(!themes.isEmpty)
        for theme in themes {
            let variants: [(tokens: ThemeTokens, inLight: Bool)] = switch theme.variants {
            case let .lightDark(light, dark): [(light, true), (dark, false)]
            case let .single(tokens): [(tokens, tokens.isLight)]
            }
            for (tokens, inLight) in variants {
                for name in ["systemText", "errorText"] {
                    let text = try #require(tokens.color(named: name, inLight: inLight))
                    for card in [tokens.surface, tokens.background] {
                        #expect(text.contrast(with: card) >= 4.5, "\(theme.id) \(inLight ? "light" : "dark") \(name)")
                    }
                }
            }
        }
    }
}
