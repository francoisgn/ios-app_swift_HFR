// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
@testable import SwiftHFR
import Testing

/// #1123: the text of an Alerte Qualitay can be reported, through the app's support page.
@MainActor
struct QualityAlertReportTests {
    private func row(link: String) throws -> QualityAlertsModel.Row {
        let item = AQFeedItem(
            topicTitle: "Sujet", title: "Alerte", comment: "commentaire", initiator: "membre",
            publishedAt: Date(timeIntervalSince1970: 1_798_000_000),
            link: try #require(URL(string: link))
        )
        return QualityAlertsModel.Row(item: item, isNew: false, target: ReaderTarget(link: link))
    }

    /// The reference names the alert, not only the forum message; a row whose link opens nothing in the app can be reported too.
    @Test(arguments: [
        "https://forum.hardware.fr/forum2.php?config=hfr.inc&cat=13&post=96827&numreponse=59533822#t59533822",
        "https://example.invalid/page"
    ])
    func confirmingCopiesTheAlertsReferenceAndOpensTheSupportPage(link: String) throws {
        var copied: [String] = []
        let support = try #require(URL(string: "https://www.francois-g.com/hfr/assistance/"))
        let inApp = QualityAlertReport.confirm(try row(link: link), defaultBrowser: false) { copied.append($0) }
        #expect(inApp == .inAppBrowser(support))
        #expect(copied == ["Alerte Qualitay « Alerte » du 2026-12-23T04:26:40Z, sur le message \(link)"])
        #expect(!copied[0].contains("membre"), "the request is public: no pseudo")
        let outside = QualityAlertReport.confirm(try row(link: link), defaultBrowser: true) { _ in }
        #expect(outside == .defaultBrowser(support))
    }

    /// Said before leaving the app: who holds the text, what is copied, and that the request is public.
    @Test func theQuestionSaysWhereTheReportGoes() {
        let parts = [
            "service communautaire", "page d’assistance", "référence de l’alerte (titre, date, lien) sera copiée", "publique",
            "compte GitHub"
        ]
        for part in parts {
            #expect(QualityAlertReport.message.contains(part), "missing: \(part)")
        }
    }

    /// The entry is in every row's menu and asks first. Read from the source: a context menu's content is not in the accessibility
    /// tree of a hosted view until the system opens it.
    @Test func everyRowsMenuCarriesTheEntry() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "SwiftHFR/QualityAlerts/QualityAlertsView.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        #expect(source.contains(".contextMenu { rowMenu(row).menuItemsInLabelColor() }"))
        #expect(source.contains("Button(QualityAlertReport.entryTitle, systemImage: QualityAlertReport.symbol) { reporting = row }"))
        #expect(source.contains("Button(AlertVerbs.openSupport) { report(row) }"))
    }
}
