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

    /// The control: the same screen shown on the Swift theme from the start, a popped stack already on its root. The caller hides it.
    private func showControl(_ kind: String, mode: Int) async throws -> UIWindow {
        let path = StackPath()
        path.screens = []
        return try await showLive(kind, themeModel(mode: mode), themed: true, path: path)
    }

    /// Whether `window`, sampled as `after` once settled, is pixel for pixel `control`, sampled as `expected`. The screen is at
    /// that moment. The tab bar's glass is the system's and still fades then: on iOS 26.5 it reached its colour 0.8 to 1 s after
    /// the change, its last step 1/255 (#1169), so both windows are read again until they are the same, five times in a row.
    private func expectSame(
        _ window: UIWindow, _ after: [[Int]], as control: UIWindow, _ expected: [[Int]], _ what: String
    ) async {
        let bars = Self.tabBars(in: window)
        let screen = after.indices.filter { index in !bars.contains { $0.contains(samplePoint(index, in: window.bounds.size)) } }
        #expect(!screen.isEmpty)
        #expect(screen.map { after[$0] } == screen.map { expected[$0] }, "\(what): \(report(after, expected))")
        var last = (after, expected), same = 0
        let settles = await until(every: .milliseconds(50)) {
            last = (samples(of: window), samples(of: control))
            same = last.0 == last.1 ? same + 1 : 0
            return same >= 5
        }
        #expect(settles, "\(what), with the tab bar: \(report(last.0, last.1))")
    }

    /// The frames of the tab bars shown in `window`.
    private static func tabBars(in window: UIWindow) -> [CGRect] {
        DuoComposerHost.views(in: window).compactMap { $0 as? UITabBar }.filter { !$0.isHidden }.map { $0.convert($0.bounds, to: window) }
    }

    /// Samples `window` once settled in `scheme`.
    private func settled(_ window: UIWindow, _ scheme: UIUserInterfaceStyle) async -> [[Int]] {
        _ = await until { window.traitCollection.userInterfaceStyle == scheme }
        try? await Task.sleep(for: .milliseconds(600))
        _ = samples(of: window)
        try? await Task.sleep(for: .milliseconds(200))
        return samples(of: window)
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
        let controlWindow = try await showControl(kind, mode: mode)
        defer { controlWindow.isHidden = true }
        let control = await settled(controlWindow, scheme)
        await expectSame(window, after, as: controlWindow, control, "\(kind), \(from) → Swift, mode \(mode)")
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
        let controlWindow = try await showControl(kind, mode: 1 - mode)
        defer { controlWindow.isHidden = true }
        let control = await settled(controlWindow, flipped)
        await expectSame(window, after, as: controlWindow, control, "\(kind), mode \(mode) then flipped")
    }
}
