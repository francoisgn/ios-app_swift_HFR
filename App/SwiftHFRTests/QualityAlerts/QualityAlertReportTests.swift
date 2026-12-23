import Foundation
import HFRModels
@testable import SwiftHFR
import Testing

/// #1123: the text of an Alerte Qualitay can be reported, through the app's support page.
@MainActor
struct QualityAlertReportTests {
    private func row(link: String) throws -> QualityAlertsModel.Row {
        let item = AQFeedItem(
            topicTitle: "Sujet", title: "Alerte", comment: "commentaire", initiator: "membre", publishedAt: nil,
            link: try #require(URL(string: link))
        )
        return QualityAlertsModel.Row(item: item, isNew: false, target: ReaderTarget(link: link))
    }

    /// The link names the alert in the request; a row whose link opens nothing in the app can be reported too.
    @Test(arguments: [
        "https://forum.hardware.fr/forum2.php?config=hfr.inc&cat=13&post=96827&numreponse=59533822#t59533822",
        "https://example.invalid/page"
    ])
    func confirmingCopiesTheAlertsLinkAndOpensTheSupportPage(link: String) throws {
        var copied: [String] = []
        let support = try #require(URL(string: "https://www.francois-g.com/hfr/assistance/"))
        let inApp = QualityAlertReport.confirm(try row(link: link), defaultBrowser: false) { copied.append($0.absoluteString) }
        #expect(inApp == .inAppBrowser(support))
        #expect(copied == [link])
        let outside = QualityAlertReport.confirm(try row(link: link), defaultBrowser: true) { copied.append($0.absoluteString) }
        #expect(outside == .defaultBrowser(support))
    }

    /// Said before leaving the app: who holds the text, what is copied, and that the request is public.
    @Test func theQuestionSaysWhereTheReportGoes() {
        for part in ["service communautaire", "page d’assistance", "lien de l’alerte sera copié", "publique", "compte GitHub"] {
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
