// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRModels
import HFRStorage
@testable import SwiftHFR
import SwiftUI
import Testing
import UIKit

/// The path of `PoppedRoot`, so a test can pop the pushed screen.
@MainActor @Observable
private final class StackPath {
    var screens = [1]
}

/// A stack whose root is a screen that paints nothing, with a pushed screen over it (the test pops it): the root is covered, so
/// out of the window, while the change happens (review r2 of #1675).
private struct PoppedRoot: View {
    let model: ThemeSettingsModel
    let path: StackPath
    var themed = true
    var body: some View {
        @Bindable var path = path
        NavigationStack(path: $path.screens) {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).screenBackground(themed)
                .navigationDestination(for: Int.self) { _ in
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).screenBackground(themed)
                }
        }
        .appTheme(model)
    }
}

/// A full-screen cover holding a screen with no stack, as the image viewer's (the reader composer's cover is gone since #1034).
private struct CoverRoot: View {
    let model: ThemeSettingsModel
    var themed = true
    var body: some View {
        Color.clear
            .fullScreenCover(isPresented: .constant(true)) {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).screenBackground(themed)
            }
            .appTheme(model)
    }
}

/// The Plus tab (`RootTabsView`): a tab whose stack pushed a screen by `navigationDestination(item:)` over its root (review r3).
private struct PlusTabRoot: View {
    let model: ThemeSettingsModel
    var themed = true
    @State private var entry: Int? = 1
    var body: some View {
        TabView {
            Tab("Plus", systemImage: "ellipsis") {
                NavigationStack {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).screenBackground(themed)
                        .navigationDestination(item: $entry) { _ in
                            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).screenBackground(themed)
                        }
                }
            }
        }
        .appTheme(model)
    }
}

/// A split view collapsed by a compact width, as the iPhone's Catégories, Favoris and Messages (`RootTabsView.swift:88,108`,
/// `MessagesRootView.swift:16`), with screens that paint nothing (review r3).
private struct CollapsedSplitRoot: View {
    let model: ThemeSettingsModel
    var themed = true
    var body: some View {
        NavigationSplitView {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).screenBackground(themed)
        } content: {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).screenBackground(themed)
        } detail: {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).screenBackground(themed)
        }
        .appTheme(model)
    }
}

/// #1673: a screen outlives a change of theme, so after the change it must look exactly as the same screen shown on the new theme
/// from the start, pixel for pixel, over a red host view. (Before #1026 the change went back to the Legacy theme's system fill,
/// `ScreenFillCarrier`; that look left with the Legacy theme.)
extension AppThemeTests {
    nonisolated static let liveKinds = ["list", "plain", "pushed", "split", "sheet", "cover", "popped", "plus-tab", "collapsed"]

    /// `screen(_:_:themed:)` and the roots of this file. `path` pops the « popped » kind.
    private func liveScreen(_ kind: String, _ model: ThemeSettingsModel, themed: Bool, path: StackPath = StackPath()) -> AnyView {
        switch kind {
        case "cover": AnyView(CoverRoot(model: model, themed: themed))
        case "popped": AnyView(PoppedRoot(model: model, path: path, themed: themed))
        case "plus-tab": AnyView(PlusTabRoot(model: model, themed: themed))
        case "collapsed": AnyView(CollapsedSplitRoot(model: model, themed: themed))
        default: screen(kind, model, themed: themed)
        }
    }

    /// The window of `kind`: an iPhone's compact width for the Plus tab and the collapsed split, as
    /// `aCollapsedSplitViewShowsTheThemesBackground`.
    private func liveSize(_ kind: String) -> CGSize {
        ["plus-tab", "collapsed"].contains(kind) ? CGSize(width: 320, height: 600) : CGSize(width: 1100, height: 700)
    }

    /// Shows `kind` over a red host view; a compact kind is required to be compact.
    private func showLive(_ kind: String, _ model: ThemeSettingsModel, themed: Bool, path: StackPath) async throws -> UIWindow {
        let window = try show(liveScreen(kind, model, themed: themed, path: path), size: liveSize(kind), host: .red)
        if liveSize(kind).width < 400 {
            let compact = await until { window.rootViewController?.traitCollection.horizontalSizeClass == .compact }
            try #require(compact, "\(kind): this window is not compact-width")
        }
        return window
    }

    /// The control: the same screen shown on the Swift theme from the start, a popped stack already on its root.
    private func control(_ kind: String, mode: Int, scheme: UIUserInterfaceStyle) async throws -> [[Int]] {
        let path = StackPath()
        path.screens = []
        let window = try await showLive(kind, themeModel(mode: mode), themed: true, path: path)
        defer { window.isHidden = true }
        return await settled(window, scheme)
    }

    /// Samples `window` once settled in `scheme`.
    private func settled(_ window: UIWindow, _ scheme: UIUserInterfaceStyle) async -> [[Int]] {
        _ = await until { window.traitCollection.userInterfaceStyle == scheme }
        try? await Task.sleep(for: .milliseconds(600))
        _ = samples(of: window)
        try? await Task.sleep(for: .milliseconds(200))
        return samples(of: window)
    }

    /// Whether `window`, sampled as `after`, is pixel for pixel the `control`, but for what the system's bars draw themselves: the
    /// samples in the frame of a navigation or tab bar where the control shows something else than the screen's fill. That is the
    /// tab bar's glass and the shadows round it and round the back button. The glass fades in its own time (#1169): on iOS 26.5 it
    /// took up to 1 s after a flip to dark, its last step 1/255, and on a loaded machine it stood still on its way, 12 s in one
    /// case, so no moment is right to compare it. The bars' other samples show the fill, and are compared like the screen's.
    private func expectSame(_ window: UIWindow, _ after: [[Int]], as control: [[Int]], kind: String, _ what: String) throws {
        try #require(after.count == 48 && control.count == 48, "\(what): no picture")
        let bars = DuoComposerHost.views(in: window).filter { ($0 is UITabBar || $0 is UINavigationBar) && !$0.isHidden }
            .map { $0.convert($0.bounds, to: window) }
        let inBars = control.indices.filter { index in bars.contains { $0.contains(samplePoint(index, in: window.bounds.size)) } }
        // Only « plus-tab » has bars over samples, a row of six under each; the bars drew over 2 to 6 of the 12.
        #expect(inBars.count == (kind == "plus-tab" ? 12 : 0), "\(what): \(inBars.count) samples in the bars \(bars)")
        let drawn = inBars.filter { control[$0] != control[30] }
        #expect(drawn.count <= 6, "\(what): the bars draw over \(drawn)")
        let compared = control.indices.filter { !drawn.contains($0) }
        #expect(compared.map { after[$0] } == compared.map { control[$0] }, "\(what): \(report(after, control)), bars \(drawn)")
    }

    private func report(_ after: [[Int]], _ control: [[Int]]) -> String {
        let differing = zip(after, control).enumerated().filter { $0.element.0 != $0.element.1 }
        return "\(differing.count) of 48, \(differing.prefix(3).map { "\($0.offset): \($0.element.0) vs \($0.element.1)" })"
    }

    /// Changes a shown screen from another theme to Swift. `start` is `<from> <mode>`, mode 0 light, 1 dark. On 5e378ff2 and on
    /// 8febf433 a change of fill showed the red host over a stack root and a pushed screen.
    @Test(arguments: AppThemeTests.liveKinds, ["og-gris 0", "og-gris 1", "og-clair 0", "og-clair 1"])
    func afterALiveChangeAScreenIsPixelIdenticalToOneShownOnTheNewTheme(kind: String, start: String) async throws {
        let parts = start.split(separator: " ")
        let from = String(parts[0]), mode = Int(parts[1]) ?? 0
        let scheme: UIUserInterfaceStyle = mode == 1 ? .dark : .light
        let model = themeModel(mode: mode, theme: from)
        let path = StackPath()
        let window = try await showLive(kind, model, themed: true, path: path)
        defer { window.isHidden = true }
        // OG gris and OG clair have one variant: they impose their scheme.
        let before = await settled(window, window.traitCollection.userInterfaceStyle)
        model.select(model.catalog.theme(id: "swift"))
        _ = await settled(window, scheme)
        // The « popped » root was covered during the change; it comes back now.
        path.screens = []
        let after = await settled(window, scheme)
        let control = try await control(kind, mode: mode, scheme: scheme)
        try expectSame(window, after, as: control, kind: kind, "\(kind), \(from) → Swift, mode \(mode)")
        // The check can fail: the screen showed the first theme before the change (the cover has no container to paint, so it
        // shows the system's cover on every theme).
        if kind != "cover" {
            #expect(before != control, "\(kind): \(from), mode \(mode) showed the same screen as Swift")
        }
    }

    /// Swift → OG gris → Swift, then iOS flips the appearance. The fill given back follows the flip (review r2: a colour captured
    /// at first sight could have been resolved for one appearance).
    @Test(arguments: ["plain", "pushed", "popped", "plus-tab", "collapsed"], [0, 1])
    func aFillGivenBackFollowsALaterFlip(kind: String, mode: Int) async throws {
        let model = themeModel(mode: mode)
        let first: UIUserInterfaceStyle = mode == 1 ? .dark : .light, flipped: UIUserInterfaceStyle = mode == 1 ? .light : .dark
        let path = StackPath()
        let window = try await showLive(kind, model, themed: true, path: path)
        defer { window.isHidden = true }
        _ = await settled(window, first)
        model.select(model.catalog.theme(id: "og-gris"))
        try? await Task.sleep(for: .milliseconds(600))
        model.select(model.catalog.theme(id: "swift"))
        _ = await settled(window, first)
        path.screens = []
        _ = await settled(window, first)
        model.mode = mode == 1 ? .light : .dark
        let after = await settled(window, flipped)
        let control = try await control(kind, mode: 1 - mode, scheme: flipped)
        // The theme's own colour, not only the control's: the same defect would make both wrong (review of #1188).
        let red = flipped == .dark ? Self.swiftDarkRed : Self.swiftLightRed
        #expect(after.count == 48 && Self.near(after[30][0], red), "\(kind), mode \(mode) then flipped: not the theme's fill")
        try expectSame(window, after, as: control, kind: kind, "\(kind), mode \(mode) then flipped")
    }
}
