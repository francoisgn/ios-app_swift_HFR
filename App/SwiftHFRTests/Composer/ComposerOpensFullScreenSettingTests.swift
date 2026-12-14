import HFRStorage
@testable import SwiftHFR
import SwiftUI
import Testing

/// #1034 (operator, 2026-12-13): Réglages › Rédaction › « Ouvrir en plein écran par défaut », off by default. On, a reply (a
/// quote is one), an edit and an MP reply open the composer at full height, and the « Plein écran » toggle still reduces it; a new
/// message and a new topic open full screen either way, with no toggle (#1137). An iPad and an iPhone in landscape stay full.
@MainActor
struct ComposerOpensFullScreenSettingTests {
    @Test func offByDefault() {
        #expect(!GeneralSettingsModel(store: InMemorySettingsStore()).composerOpensFullScreen)
        #expect(ComposerHeight.shown(chosen: nil, isPhone: true, verticalSizeClass: .regular, startsFull: false) == .partial)
    }

    @Test func onAReplyOrAnEditOpensFullAndTheToggleStillReducesIt() {
        #expect(ComposerHeight.shown(chosen: nil, isPhone: true, verticalSizeClass: .regular, startsFull: true) == .full)
        #expect(ComposerHeight.offersToggle(isPhone: true, verticalSizeClass: .regular), "the toggle stays")
        #expect(ComposerHeight.shown(chosen: .partial, isPhone: true, verticalSizeClass: .regular, startsFull: true) == .partial)
        #expect(ComposerHeight.shown(chosen: .full, isPhone: true, verticalSizeClass: .regular, startsFull: true) == .full)
    }

    @Test(arguments: [false, true])
    func newContentOpensFullWithNoToggleEitherWay(startsFull: Bool) {
        let shown = ComposerHeight.shown(
            chosen: .partial, isPhone: true, verticalSizeClass: .regular, opensFull: true, startsFull: startsFull
        )
        #expect(shown == .full)
        #expect(!ComposerHeight.offersToggle(isPhone: true, verticalSizeClass: .regular, opensFull: true))
    }

    /// Where there is no toggle the composer is full already: the setting changes nothing there.
    @Test(arguments: [false, true])
    func anIPadAndCompactHeightStayFull(startsFull: Bool) {
        #expect(ComposerHeight.shown(chosen: nil, isPhone: false, verticalSizeClass: .regular, startsFull: startsFull) == .full)
        #expect(ComposerHeight.shown(chosen: nil, isPhone: true, verticalSizeClass: .compact, startsFull: startsFull) == .full)
    }

    /// The setting decides only for what does not open full on its own: a reply, a quote and an edit.
    @Test func theSettingGovernsRepliesAndEdits() {
        let services = ComposerFixture.services(poster: ScriptedPoster([]))
        #expect(!ReplyComposerModel(composing: .reply(replyTarget), services: services, autosaveDelay: .seconds(60)).opensFullScreen)
        #expect(ReplyComposerModel(composing: .newPrivateMessage(newMessageTarget), services: services).opensFullScreen)
        #expect(ReplyComposerModel(composing: .newTopic(newTopicTarget), services: services).opensFullScreen)
    }

    /// Persisted: written on a change, read back by the next model (the next launch's).
    @Test func theSettingIsPersisted() {
        let store = InMemorySettingsStore()
        let general = GeneralSettingsModel(store: store)
        general.composerOpensFullScreen = true
        #expect(store.value(for: SettingKey.composerOpensFullScreen))
        #expect(GeneralSettingsModel(store: store).composerOpensFullScreen)
        general.composerOpensFullScreen = false
        #expect(!store.value(for: SettingKey.composerOpensFullScreen))
        #expect(!GeneralSettingsModel(store: store).composerOpensFullScreen)
    }
}
