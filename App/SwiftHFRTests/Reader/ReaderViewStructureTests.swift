// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import Testing

/// Guards of `TopicReaderView`'s wiring that no model test reaches (a view is not instantiable in a unit test).
struct ReaderViewStructureTests {
    /// A followed link pushes a reader through this destination: without it `follow(_:)` stays stuck on `linkedReader`, later
    /// taps are ignored and the covered reader's cleanup never runs (a regression of #595's first push removed it). The
    /// destination's binding is `LinkedReader.binding(of:)` since #912 (it keeps the view file short).
    @Test func theReaderStillPresentsAFollowedLink() throws {
        let text = try Self.source()
        #expect(text.contains(".navigationDestination(item: LinkedReader.binding(of: model))"))
        #expect(text.contains(".sheet(item: $authorMenu.profile"))
        #expect(text.contains("ReaderAuthorMenuSheet(flow: authorMenu"))
    }

    /// #1174: the registry knows the account's own pseudo, so an own message whose edit link is missing is not offered « Alerter ».
    @Test func theMenuKnowsTheAccountsOwnPseudo() throws {
        let text = try Self.source()
        #expect(text.contains("let lists = services.pseudoLists"))
        #expect(text.contains("model.install(MessageActionRegistry(handlers, isOwnAuthor: { lists?.isOwn($0) ?? false }))"))
    }

    private static func source() throws -> String {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "SwiftHFR/Reader/TopicReaderView.swift")
        return try String(contentsOf: url, encoding: .utf8)
    }
}
