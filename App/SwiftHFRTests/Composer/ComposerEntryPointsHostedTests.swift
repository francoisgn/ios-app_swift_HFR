// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRStorage
@testable import SwiftHFR
import SwiftUI
import Testing
import UIKit

@MainActor
private final class EntryProbeBox {
    var frames: [ComposerLayoutProbe.Part: CGRect] = [:]
    var layout = ComposerCardLayout()

    var probe: ComposerLayoutProbe {
        ComposerLayoutProbe(frame: { [weak self] part, frame in self?.frames[part] = frame }, layout: { [weak self] in self?.layout = $0 })
    }
}

@MainActor
@Observable
private final class EntryReaderState {
    var composer: ReplyComposerModel?
    var docked: DockedComposer?
    init(_ composer: ReplyComposerModel?) { self.composer = composer }
}

/// The reader's presenter with no forced placement, as the reply, edit and author-menu MP flows attach it.
private struct EntryReader: View {
    @Bindable var state: EntryReaderState

    var body: some View {
        EntryPage(state: state).modifier(ReaderComposerPresenter(composer: $state.composer) { _, _ in })
    }
}

private struct EntryPage: View {
    let state: EntryReaderState
    @Environment(\.dockedComposer) private var docked

    var body: some View {
        Color.gray.onChange(of: docked, initial: true) { _, value in state.docked = value }
    }
}

/// #1034: the modern composer is the only one (#904 left Réglages › Expérimental), on every composer entry point, and
/// Réglages › Rédaction › « Ouvrir en plein écran par défaut » opens it full screen.
///
/// On an iPhone, drawn by the modern composer's parts and seen through `ComposerLayoutProbe`: the floating close, drafts and send
/// buttons and the close glyph (`FloatingComposerButtons`), the reader's docked bar fill (`DockedComposerBar`), the editor's height
/// toggle (`ComposerEditorCard`, where `ComposerHeight.offersToggle`); by their effect: the controls inside the card
/// (`ComposerChrome.controlsInCard`), the partial height (the editor capped at `ComposerCardLayout.editorHeight`, read from the
/// layout, so the check does not depend on a software keyboard) or, with the setting on, the full height with the toggle still
/// there; the docked placement (`ComposerPlacement`): the page sees the docked composer at its height, nothing is presented.
///
/// On an iPad none of these parts is drawn: legacy's bar and its title, the row under the card, a full-height sheet, and in the
/// reader a sheet that does not cover the screen; the setting changes nothing there.
///
/// Every run stores « Composer moderne » off, as a build before #1034 could have: the value is ignored on read.
@MainActor
@Suite(.serialized)
struct ComposerEntryPointsHostedTests {
    /// A composer's way in: a list's sheet (a new topic's, a reply's), a new MP's sheet, or the reader's presenter.
    enum Entry: CaseIterable, Sendable {
        case listSheet, newMessageSheet, reader
    }

    /// Drawn only by the modern composer (the toggle only where it offers it).
    private static let modernOnlyParts: Set<ComposerLayoutProbe.Part> = [.close, .drafts, .send, .closeGlyph, .fill, .heightToggle]
    /// Drawn by the floating buttons of every modern composer (drafts only where a topic archives drafts).
    private static let floatingParts: Set<ComposerLayoutProbe.Part> = [.close, .send, .closeGlyph]
    /// A window of an iPhone 18 Pro's size.
    private static let window = CGSize(width: 402, height: 874)

    private var isPhone: Bool { UIDevice.current.userInterfaceIdiom == .phone }

    private struct Hosted {
        let box: EntryProbeBox
        /// The reader's page: the docked composer it sees; nil for a list's sheet.
        let docked: DockedComposer?
        /// The reader's presentation, nil when the composer is the docked bar or a list's sheet.
        let presentation: UIModalPresentationStyle?
    }

    private func model(_ entry: Entry) -> ReplyComposerModel {
        switch entry {
        case .listSheet, .reader:
            ComposerFixture.model(poster: ScriptedPoster([]))
        case .newMessageSheet:
            ReplyComposerModel(
                composing: .newPrivateMessage(newMessageTarget), services: ComposerFixture.services(poster: ScriptedPoster([])),
                autosaveDelay: .seconds(60)
            )
        }
    }

    private func host(_ entry: Entry, opensFullByDefault: Bool) async throws -> Hosted {
        let box = EntryProbeBox()
        let store = InMemorySettingsStore()
        // A build before #1034 stored the switch (off by default since #855): ignored on read.
        store.set(false, for: SettingKey.experimentalModernComposer)
        let general = GeneralSettingsModel(store: store)
        general.composerOpensFullScreen = opensFullByDefault
        let model = model(entry)
        let state = EntryReaderState(model)
        let root: AnyView = switch entry {
        case .listSheet, .newMessageSheet: AnyView(ReplyComposerView(model: model, placement: .sheet) { _ in })
        case .reader: AnyView(EntryReader(state: state))
        }
        let scene = try #require(UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)
        let controller = UIHostingController(
            rootView: root
                .environment(OptionalFeatureSettings(store: store))
                .environment(general)
                .environment(\.composerLayoutProbe, box.probe)
                // An accessibility size opens the composer at full height (#749): pinned so the partial card is seen.
                .environment(\.dynamicTypeSize, .large)
                .appTypography(TextScale(percent: 100), density: .regular)
        )
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: Self.window)
        window.rootViewController = controller
        window.isHidden = false
        defer { window.isHidden = true }
        await until(every: .milliseconds(50)) { model.canEdit }
        model.update(text: "Bonjour")
        await until(every: .milliseconds(50)) {
            window.layoutIfNeeded()
            return box.frames[.controls] != nil && box.frames[.card] != nil
        }
        try await Task.sleep(for: .milliseconds(300))
        let presentation = entry == .reader ? controller.presentedViewController?.modalPresentationStyle : nil
        return Hosted(box: box, docked: entry == .reader ? state.docked : nil, presentation: presentation)
    }

    @Test(arguments: Entry.allCases, [false, true])
    func theModernComposerOnEveryEntryPoint(entry: Entry, opensFullByDefault: Bool) async throws {
        let hosted = try await host(entry, opensFullByDefault: opensFullByDefault)
        let frames = hosted.box.frames
        let card = try #require(frames[.card], "the composer is laid out")
        let controls = try #require(frames[.controls])
        let editor = try #require(frames[.editor])
        let cap = hosted.box.layout.editorHeight
        let drawn = Set(frames.keys)
        if isPhone {
            #expect(Self.floatingParts.isSubset(of: drawn), "\(entry): \(drawn)")
            #expect(card.insetBy(dx: -0.5, dy: -0.5).contains(controls), "\(entry): controls in the card")
            #expect(frames[.title] == nil, "\(entry): no title strip (#972)")
            if entry == .newMessageSheet {
                // A new private message opens full screen with no way to shrink it (#1137), whatever the setting.
                #expect(editor.height > cap + 1, "\(entry): full height, the editor past the partial cap \(cap): \(editor)")
                #expect(frames[.heightToggle] == nil, "\(entry): no height toggle")
            } else if opensFullByDefault {
                #expect(editor.height > cap + 1, "\(entry): full height by default, the editor past the partial cap \(cap): \(editor)")
                #expect(frames[.heightToggle] != nil, "\(entry): the toggle still reduces it")
            } else {
                #expect(abs(editor.height - cap) < 1, "\(entry): partial height, the editor at its cap \(cap): \(editor)")
                #expect(frames[.heightToggle] != nil, "\(entry): the height toggle")
            }
            if entry != .newMessageSheet { #expect(frames[.drafts] != nil, "\(entry): a topic reply archives drafts") }
            if entry == .reader {
                #expect(frames[.fill] != nil, "the docked bar")
                #expect(hosted.docked == (opensFullByDefault ? .full : .partial))
                #expect(hosted.presentation == nil, "docked, not presented")
            }
        } else {
            #expect(drawn.isDisjoint(with: Self.modernOnlyParts), "\(entry): \(drawn.intersection(Self.modernOnlyParts))")
            #expect(frames[.title] != nil, "\(entry): legacy's bar and its title")
            #expect(controls.minY >= card.maxY - 0.5, "\(entry): the row under the card, card \(card), controls \(controls)")
            #expect(editor.height > cap + 1, "\(entry): full height, the editor past the partial cap \(cap): \(editor)")
            if entry == .reader {
                #expect(hosted.docked == nil, "the page sees no docked composer")
                let presentation = try #require(hosted.presentation, "presented")
                // `coversTheScreen` (ComposerPlacementSwitchHostedTests.swift): an iPad's reader composer is a sheet.
                #expect(!presentation.coversTheScreen, "a sheet on an iPad")
            }
        }
    }
}
