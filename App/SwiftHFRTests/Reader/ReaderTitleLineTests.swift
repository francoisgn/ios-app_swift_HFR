// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Foundation
import HFRModels
import HFRStorage
@testable import SwiftHFR
import Testing

/// The reader's title (#978): a tap that opens the page sheet, and the page bubble that the
/// iPhone Duo has on by default (operator, 2026-12-09).
@MainActor
struct ReaderTitleLineTests {
    private func page(_ current: Int, of max: Int) -> ReaderPage {
        ReaderPage(topicID: nil, title: "Sujet", currentPage: current, maxPage: max, messages: [])
    }

    private static func source(_ path: String) throws -> String {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appending(path: "SwiftHFR/\(path)"), encoding: .utf8)
    }

    /// #978 (operator, 2026-12-13): legacy's « Page x / y » line is not ported under the reader's title.
    @Test func theReaderTitleCarriesNoPageLine() throws {
        let text = try Self.source("Reader/ReaderTitleWithDepth.swift")
        #expect(!text.contains("subtitle"), "ReaderTitleToolbar gives BarTitle a subtitle")
        #expect(!text.contains("PageLine"), "the reader title builds a « Page x / y » line")
    }

    /// The title's action is the closure of « … › Page… »: both set `askingPage`, which `ReaderPageSheetFlow` presents; no second path.
    @Test func theTitleAndThePageMenuPresentTheSameSheet() throws {
        let text = try Self.source("Reader/TopicReaderView.swift")
        #expect(text.contains("canChoosePage: !model.suspendsPageInteractions && !model.isLoading, askPage: { askingPage = true })"))
        #expect(text.contains("ReaderPageMenuItems(model: model, maxPage: page.maxPage, askPage: { askingPage = true })"))
        #expect(text.components(separatedBy: "ReaderPageSheetFlow(").count == 2, "one presentation of the sheet")
        let flow = try Self.source("Reader/ReaderPageSheet.swift")
        #expect(
            flow.contains("ReaderPageSheet(currentPage: page.currentPage, maxPage: page.maxPage)"), "the sheet opens at the current page")
    }

    @Test func aTitleWithAnActionNamesItForVoiceOver() throws {
        #expect(!ReaderTitleLine.actionHint.isEmpty)
        let text = try Self.source("Navigation/ScreenTitle/ScreenTitle.swift")
        #expect(text.contains(".accessibilityAction(named: Text(actionHint), action)"))
    }

    @Test func theTitleOpensThePageSheetOnlyWhenThereIsAPageToChooseAndTheComposerIsClosed() {
        #expect(ReaderTitleLine.offersPageChoice(page: page(2, of: 4), allowed: true))
        #expect(!ReaderTitleLine.offersPageChoice(page: page(2, of: 4), allowed: false), "a composer open over the page")
        #expect(!ReaderTitleLine.offersPageChoice(page: page(1, of: 1), allowed: true))
        #expect(!ReaderTitleLine.offersPageChoice(page: nil, allowed: true))
    }

    @Test func aTitleWithAnActionIsAHeaderAndAButtonAndOneWithoutStaysAHeaderOnly() {
        #expect(BarTitle.actionTraits.contains(.isHeader) && BarTitle.actionTraits.contains(.isButton))
        #expect(!BarTitle.traits.contains(.isButton))
    }

    /// The default depends on the device class; the user's own choice, either way, always wins.
    @Test(arguments: [PhoneDisplayKind.duoCover, .duoInner])
    func theBubbleIsOnByDefaultOnTheDuoAndTheUserCanTurnItOff(kind: PhoneDisplayKind) {
        let store = InMemorySettingsStore()
        let settings = OptionalFeatureSettings(store: store)
        #expect(PageBubbleOption.isOn(settings, on: kind))
        #expect(!PageBubbleOption.isOn(settings, on: .other))
        #expect(PageBubbleOption.isOn(nil, on: kind), "no environment (previews): the default of the device class")
        settings.set(.pageBubble, isOn: false)
        #expect(!PageBubbleOption.isOn(settings, on: kind))
        #expect(store.rawValue(forKey: "experimental.pageBubble") == .bool(false))
        #expect(!PageBubbleOption.isOn(OptionalFeatureSettings(store: store), on: kind), "the choice survives a relaunch")
    }

    @Test func elsewhereTheBubbleStaysOffByDefaultAndTheOtherOptionsOnTheDuoToo() {
        let settings = OptionalFeatureSettings(store: InMemorySettingsStore())
        #expect(!PageBubbleOption.isOn(settings, on: .other))
        for feature in OptionalFeature.allCases where feature != .pageBubble {
            #expect(!settings.isOn(feature, on: .duoInner), "\(feature)")
        }
        settings.set(.pageBubble, isOn: true)
        #expect(PageBubbleOption.isOn(settings, on: .other))
    }
}
