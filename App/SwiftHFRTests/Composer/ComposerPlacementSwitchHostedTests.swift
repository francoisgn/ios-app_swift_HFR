// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRStorage
@testable import SwiftHFR
import SwiftUI
import Testing
import UIKit

/// The presenter left to the app's rule (no forced placement), as the reply, edit and author-menu MP flows attach it: on an iPhone
/// the docked bar, never a presentation; on an iPad a sheet, never the screen covered. Legacy's full-screen cover is gone (#1034),
/// and a « Composer moderne » value stored by an earlier build (#904, off by default since #855) is ignored on read.
@MainActor
@Suite(.serialized)
struct ComposerPlacementSwitchHostedTests {
    /// What the store holds of the retired switch.
    enum OldSwitch: CaseIterable, Sendable {
        case absent, storedOff, storedOn
    }

    @Test(arguments: OldSwitch.allCases)
    func theReaderDocksOnAnIPhoneAndShowsASheetOnAnIPadWhateverTheOldSwitch(stored: OldSwitch) async throws {
        let store = InMemorySettingsStore()
        if stored != .absent { store.set(stored == .storedOn, for: SettingKey.experimentalModernComposer) }
        let state = SwitchState(ComposerFixture.model(poster: ScriptedPoster([])))
        let host = UIHostingController(rootView: SwitchHost(state: state).environment(OptionalFeatureSettings(store: store)))
        let scene = try #require(UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        if UIDevice.current.userInterfaceIdiom == .phone {
            await until { state.docked != nil }
            #expect(state.docked == .partial, "the page sees the docked composer")
            #expect(host.presentedViewController == nil, "docked, not presented")
        } else {
            await until { host.presentedViewController != nil }
            let presented = try #require(host.presentedViewController, "presented")
            #expect(!presented.modalPresentationStyle.coversTheScreen, "\(presented.modalPresentationStyle.rawValue)")
            #expect(state.docked == nil, "the page sees no docked composer")
        }
    }
}

@MainActor
@Observable
private final class SwitchState {
    var composer: ReplyComposerModel?
    var docked: DockedComposer?
    init(_ composer: ReplyComposerModel?) { self.composer = composer }
}

/// The reader's presenter with no forced placement; the page reports what it sees of the composer.
private struct SwitchHost: View {
    @Bindable var state: SwitchState

    var body: some View {
        DockedReader(state: state).modifier(ReaderComposerPresenter(composer: $state.composer) { _, _ in })
    }
}

private struct DockedReader: View {
    let state: SwitchState
    @Environment(\.dockedComposer) private var docked

    var body: some View {
        Color.gray.onChange(of: docked, initial: true) { _, value in state.docked = value }
    }
}

extension UIModalPresentationStyle {
    /// A full-screen presentation: UIKit's `.fullScreen` or `.overFullScreen`, which SwiftUI's `fullScreenCover` uses (measured on
    /// the iOS 27.0 simulator, CI run of #985). Either one covers the whole screen; a sheet (`.pageSheet`, `.formSheet`) does not.
    var coversTheScreen: Bool { self == .fullScreen || self == .overFullScreen }
}
