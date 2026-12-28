// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRClient
import HFRModels
import HFRStorage
@testable import SwiftHFR
import Testing

/// « Alertes confirmées seulement » (#1067): the Plus badge counts only new AQs reported at least twice when the setting is on;
/// the list and its rows are the same either way, each row saying how many times its alert was reported.
@MainActor
struct QualityAlertsConfirmedOnlyTests {
    typealias Support = QualityAlertsTestSupport

    /// The captured feed (`T01`: every item reported once) with the first `confirmed` items reported `reports` times. `T01` holds
    /// no count above 1 (pending capture): the count is set on the parsed items, as `inForum25` sets a category.
    private static func items(confirmed: Int, reports: Int = 2) throws -> [AQFeedItem] {
        var items = try Support.capturedItems()
        for index in 0..<confirmed { items[index].reportCount = reports }
        return items
    }

    @Test func theSettingIsOffByDefaultAndTheBadgeCountsEveryNewItem() async throws {
        let store = InMemorySettingsStore()
        #expect(store.value(for: SettingKey.aqConfirmedOnly) == false)
        let model = Support.model(source: FakeQualityAlertsSource(items: try Self.items(confirmed: 3)), store: store)
        await model.refreshCount()
        #expect(model.unreadCount == 25)
    }

    @Test func onTheBadgeCountsOnlyNewItemsReportedTwiceOrMore() async throws {
        let store = InMemorySettingsStore()
        store.set(true, for: SettingKey.aqConfirmedOnly)
        let model = Support.model(source: FakeQualityAlertsSource(items: try Self.items(confirmed: 3)), store: store)
        await model.refreshCount()
        #expect(model.unreadCount == 3)
    }

    @Test func theLastCheckStillAppliesWhenTheSettingIsOn() async throws {
        // The two items newer than the oracle's last check are the first two of `T01`; only the first is confirmed here.
        let store = InMemorySettingsStore()
        store.set(Support.lastCheckOfTheOracle, for: SettingKey.aqLastCheck)
        let model = Support.model(source: FakeQualityAlertsSource(items: try Self.items(confirmed: 1)), store: store)
        await model.refreshCount()
        #expect(model.unreadCount == 2)
        store.set(true, for: SettingKey.aqConfirmedOnly)
        await model.refreshCount()
        #expect(model.unreadCount == 1)
    }

    @Test func turningTheSettingOnOrOffRecountsTheLastFeedWithNoRequest() async throws {
        let store = InMemorySettingsStore()
        let source = FakeQualityAlertsSource(items: try Self.items(confirmed: 3))
        let model = Support.model(source: source, store: store)
        // Before any feed was read there is nothing to recount.
        store.set(true, for: SettingKey.aqConfirmedOnly)
        model.reloadSettings()
        #expect(model.unreadCount == 0 && source.calls == 0)
        await model.refreshCount()
        #expect(model.unreadCount == 3)
        store.set(false, for: SettingKey.aqConfirmedOnly)
        model.reloadSettings()
        #expect(model.unreadCount == 25)
        store.set(true, for: SettingKey.aqConfirmedOnly)
        model.reloadSettings()
        #expect(model.unreadCount == 3)
        #expect(source.calls == 1)
    }

    @Test func aChangeAfterTheListWasShownDoesNotBringTheBadgeBack() async throws {
        let store = InMemorySettingsStore()
        let model = Support.model(source: FakeQualityAlertsSource(items: try Self.items(confirmed: 3)), store: store)
        await model.refreshCount()
        await model.load()
        #expect(model.unreadCount == 0)
        store.set(true, for: SettingKey.aqConfirmedOnly)
        model.reloadSettings()
        #expect(model.unreadCount == 0)
        store.set(false, for: SettingKey.aqConfirmedOnly)
        model.reloadSettings()
        #expect(model.unreadCount == 0)
    }

    @Test func everyRowSaysHowManyTimesItWasReportedWhateverTheSetting() async throws {
        for confirmedOnly in [false, true] {
            let store = InMemorySettingsStore()
            store.set(confirmedOnly, for: SettingKey.aqConfirmedOnly)
            var items = try Self.items(confirmed: 1, reports: 4)
            items[1].reportCount = nil
            let model = Support.model(source: FakeQualityAlertsSource(items: items), store: store)
            await model.load()
            #expect(model.rows.count == 25)
            #expect(model.rows[0].reportLabel == "signalée 4 fois")
            #expect(model.rows[0].infoLeading == "par \(items[0].initiator) · signalée 4 fois")
            #expect(model.rows[1].reportLabel == nil)
            #expect(model.rows[1].infoLeading == "par \(items[1].initiator)")
            #expect(model.rows[2].reportLabel == "signalée 1 fois")
        }
    }

    @Test func theRéglagesSwitchWritesTheSetting() {
        let store = InMemorySettingsStore()
        let general = GeneralSettingsModel(store: store)
        #expect(!general.qualityAlertsConfirmedOnly)
        general.qualityAlertsConfirmedOnly = true
        #expect(store.value(for: SettingKey.aqConfirmedOnly))
        #expect(GeneralSettingsModel(store: store).qualityAlertsConfirmedOnly)
    }

    @Test func theRowTextsSayWhatTheBadgeCounts() {
        #expect(QualityAlertsConfirmedMessages.title == "Alertes confirmées seulement")
        #expect(QualityAlertsConfirmedMessages.explanation.first?.contains("au moins 2 fois") == true)
        #expect(QualityAlertsConfirmedMessages.infoLabel.hasPrefix("À propos"))
    }
}

/// #1067: the wiring the model tests cannot see, read from the source: the Réglages row sits in « Général », and the AQ row's info
/// line is `Row.infoLeading`, which carries the report count.
struct QualityAlertsConfirmedOnlySourceTests {
    private static func source(_ path: String) throws -> String {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "SwiftHFR/\(path)")
        return try String(contentsOf: url, encoding: .utf8)
    }

    @Test func theRéglagesRowIsInGeneral() throws {
        let text = try Self.source("Settings/SettingsView.swift")
        let start = try #require(text.range(of: "ThemedSection(\"Général\")"))
        let rest = text[start.upperBound...]
        let general = rest[..<(rest.range(of: "ThemedSection(")?.lowerBound ?? rest.endIndex)]
        #expect(general.contains("QualityAlertsConfirmedRow(general: general)"))
    }

    @Test func theAlertRowShowsTheReportCount() throws {
        let text = try Self.source("QualityAlerts/QualityAlertsView.swift")
        #expect(text.contains("RowInfo(leading: row.infoLeading,"))
        #expect(!text.contains("leading: \"par "), "the row builds its own info line instead of `infoLeading`")
    }
}
