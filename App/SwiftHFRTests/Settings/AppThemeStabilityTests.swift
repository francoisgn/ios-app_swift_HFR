// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRModels
import HFRStorage
@testable import SwiftHFR
import SwiftUI
import Testing
import UIKit

/// What `appScreenBackground()` must not do (LOT-122, #1673): rebuild the screen below it when the appearance flips or the theme
/// changes. Real windows, measured against counted views and against control screens. (#1026: the Legacy theme's « style off »,
/// the one look that painted nothing, left with it.)
extension AppThemeTests {
    /// A model on the manual mode `mode` (0 light, 1 dark) and the bundled theme `theme`.
    func themeModel(mode: Int, theme: String = "swift") -> ThemeSettingsModel {
        let model = ThemeSettingsModel(store: InMemorySettingsStore(["auto_theme": .int(0), "theme": .int(mode)]))
        model.select(model.catalog.theme(id: theme))
        return model
    }

    /// A scene's window with `root` in it, shown; the caller hides it.
    func show(_ root: some View, size: CGSize, host: UIColor? = nil) throws -> UIWindow {
        let scene = try #require(UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        let hosting = UIHostingController(rootView: root)
        // Not `systemBackground`: a screen that stops painting its own fill shows this through.
        hosting.view.backgroundColor = host
        window.rootViewController = hosting
        window.isHidden = false
        return window
    }

    /// The RGB of a 6 x 8 grid of pixels over the window: the whole screen, not one point.
    func samples(of window: UIWindow) -> [[Int]] {
        let size = window.bounds.size
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        guard let cgImage = image.cgImage else { return [] }
        let scale = image.scale
        return (0..<48).map { index in
            var data = [UInt8](repeating: 0, count: 4)
            let context = CGContext(
                data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
            let point = samplePoint(index, in: size)
            // Bottom-left origin.
            context?.draw(cgImage, in: CGRect(
                x: -point.x * scale, y: -(size.height - point.y) * scale, width: size.width * scale, height: size.height * scale
            ))
            return data.prefix(3).map(Int.init)
        }
    }

    /// Where `samples(of:)` reads its pixel `index`, in a window of `size`.
    func samplePoint(_ index: Int, in size: CGSize) -> CGPoint {
        CGPoint(x: (CGFloat(index % 6) + 0.5) * size.width / 6, y: (CGFloat(index / 6) + 0.5) * size.height / 8)
    }

    // MARK: Identity

    /// Counts the UIKit views SwiftUI makes: the reader's web view, a composer's editor or a list's state, rebuilt, would count again.
    private final class Counter { var made = 0 }

    private struct CountingView: UIViewRepresentable {
        let counter: Counter
        func makeUIView(context: Context) -> UIView {
            counter.made += 1
            return UIView()
        }
        func updateUIView(_ uiView: UIView, context: Context) {}
    }

    /// A counting view as the root of a stack (themed, or the plain `NavigationStack` for the control).
    private struct StackRoot: View {
        let model: ThemeSettingsModel
        let counter: Counter
        var themed = true
        var body: some View {
            Group {
                if themed {
                    ThemedNavigationStack { CountingView(counter: counter) }
                } else {
                    NavigationStack { CountingView(counter: counter) }
                }
            }
            .appTheme(model)
        }
    }

    /// The iPad layout: a counting view as the detail column (the reader), lists in the others.
    private struct CountingSplitRoot: View {
        let model: ThemeSettingsModel
        let counter: Counter
        var body: some View {
            NavigationSplitView(columnVisibility: .constant(.all)) {
                List { Text("") }.appScreenBackground()
            } content: {
                List { Text("") }.appScreenBackground()
            } detail: {
                CountingView(counter: counter).appScreenBackground()
            }
            .appTheme(model)
        }
    }

    /// Flips dark, light, dark under a themed stack and a split column: the state below `appScreenBackground()` must survive an
    /// iOS appearance switch, which the user does not control. On 76ded38f and d66cf402 (an `if`/`else` on the appearance, then an
    /// empty builder) the first made 2 views at the first dark, 4 after the round trip; the second 1. A change of theme: the next
    /// test.
    @Test(arguments: ["stack", "split"])
    func flippingTheAppearanceKeepsTheStateBelowTheModifier(kind: String) async throws {
        let model = themeModel(mode: 1)
        let counter = Counter()
        let size = CGSize(width: 1100, height: 700)
        let window = kind == "stack"
            ? try show(StackRoot(model: model, counter: counter), size: size)
            : try show(CountingSplitRoot(model: model, counter: counter), size: size)
        defer { window.isHidden = true }
        func settle(_ style: UIUserInterfaceStyle) async {
            _ = await until { window.traitCollection.userInterfaceStyle == style }
            for _ in 0..<5 {
                _ = samples(of: window)
                try? await Task.sleep(for: .milliseconds(60))
            }
        }
        await settle(.dark)
        #expect(counter.made == 1, "\(kind): shown, made \(counter.made)")
        for _ in 0..<2 {
            model.mode = .light
            await settle(.light)
            model.mode = .dark
            await settle(.dark)
        }
        #expect(counter.made == 1, "\(kind): dark, light, dark made \(counter.made)")
    }

    /// #1673: the user's own changes in Réglages › Thème, the mode and a theme for another (one with two variants, one with one),
    /// keep the state below the modifier too. On 5e378ff2 each change between two fills rebuilt it.
    @Test(arguments: ["stack", "split"])
    func changingTheStyleOrTheThemeKeepsTheStateBelowTheModifier(kind: String) async throws {
        let model = themeModel(mode: 1)
        let counter = Counter()
        let size = CGSize(width: 1100, height: 700)
        let window = kind == "stack"
            ? try show(StackRoot(model: model, counter: counter), size: size)
            : try show(CountingSplitRoot(model: model, counter: counter), size: size)
        defer { window.isHidden = true }
        func settle() async {
            for _ in 0..<5 {
                _ = samples(of: window)
                try? await Task.sleep(for: .milliseconds(60))
            }
        }
        await settle()
        #expect(counter.made == 1, "\(kind): shown, made \(counter.made)")
        let changes: [(String, () -> Void)] = [
            ("light", { model.mode = .light }), ("dark", { model.mode = .dark }),
            ("OG gris", { model.select(model.catalog.theme(id: "og-gris")) }),
            ("Swift", { model.select(model.catalog.theme(id: "swift")) }),
            ("OG clair", { model.select(model.catalog.theme(id: "og-clair")) }),
            ("Swift", { model.select(model.catalog.theme(id: "swift")) })
        ]
        for (name, change) in changes {
            change()
            await settle()
            #expect(counter.made == 1, "\(kind): after \(name), made \(counter.made)")
        }
    }

    // MARK: Every container drawn

    /// Three columns as the iPad layout builds them: two lists and a screen that is not a list.
    private struct SplitControlRoot: View {
        let model: ThemeSettingsModel
        var themed = true
        var body: some View {
            NavigationSplitView(columnVisibility: .constant(.all)) {
                List { Text("") }.screenBackground(themed)
            } content: {
                List { Text("") }.screenBackground(themed)
            } detail: {
                Text("").frame(maxWidth: .infinity, maxHeight: .infinity).screenBackground(themed)
            }
            .appTheme(model)
        }
    }

    /// A stack that has pushed a screen that is not a list (a loading or an empty state).
    private struct PushedPlainRoot: View {
        let model: ThemeSettingsModel
        var themed = true
        @State private var path = [1]
        var body: some View {
            NavigationStack(path: $path) {
                List { Text("") }.screenBackground(themed)
                    .navigationDestination(for: Int.self) { _ in
                        ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).screenBackground(themed)
                    }
            }
            .appTheme(model)
        }
    }

    /// A medium sheet holding a stack with a screen that is not a list.
    private struct SheetRoot: View {
        let model: ThemeSettingsModel
        var themed = true
        var body: some View {
            Color.clear
                .sheet(isPresented: .constant(true)) {
                    Group {
                        if themed {
                            ThemedNavigationStack { ProgressView() }
                        } else {
                            NavigationStack { ProgressView() }
                        }
                    }
                    .presentationDetents([.medium])
                }
                .appTheme(model)
        }
    }

    /// Every kind of container the modifier is applied to; `themed: false` is the control without the modifier.
    nonisolated static let kinds = ["list", "plain", "split", "pushed", "sheet"]

    func screen(_ kind: String, _ model: ThemeSettingsModel, themed: Bool) -> AnyView {
        switch kind {
        case "list": AnyView(ListRoot(model: model, themed: themed))
        case "plain": AnyView(StackRoot(model: model, counter: Counter(), themed: themed))
        case "split": AnyView(SplitControlRoot(model: model, themed: themed))
        case "pushed": AnyView(PushedPlainRoot(model: model, themed: themed))
        default: AnyView(SheetRoot(model: model, themed: themed))
        }
    }

    /// The window over a red host view, settled: a container that stops painting its fill shows the red.
    func shot(_ root: some View, style: UIUserInterfaceStyle) async throws -> [[Int]] {
        let window = try show(root, size: CGSize(width: 1100, height: 700), host: .red)
        defer { window.isHidden = true }
        _ = await until { window.traitCollection.userInterfaceStyle == style }
        try? await Task.sleep(for: .milliseconds(600))
        _ = samples(of: window)
        try? await Task.sleep(for: .milliseconds(200))
        return samples(of: window)
    }

    /// Under a theme every container differs from the system's: a list, a screen that is not a list, the three columns of a split
    /// view, a pushed screen that is not a list, a medium sheet (the control of the stability tests above).
    @Test(arguments: AppThemeTests.kinds)
    func underAThemeAScreenDiffersFromOneWithoutTheModifier(kind: String) async throws {
        let themed = try await shot(screen(kind, themeModel(mode: 1), themed: true), style: .dark)
        let control = try await shot(screen(kind, themeModel(mode: 1), themed: false), style: .dark)
        #expect(themed != control, "the theme changed nothing on \(kind)")
    }

    // MARK: Compact width and unthemed pushes

    /// The collapsed split views of the iPhone layouts (`CategoriesTabView`, `FavoritesTabView`, `MessagesRootView`): the column
    /// shown carries the theme's background. Needs a compact-width window.
    @Test func aCollapsedSplitViewShowsTheThemesBackground() async throws {
        let model = themeModel(mode: 1)
        let window = try show(SplitRoot(model: model), size: CGSize(width: 320, height: 600))
        defer { window.isHidden = true }
        let compact = await until { window.rootViewController?.traitCollection.horizontalSizeClass == .compact }
        try #require(compact, "this window is not compact-width")
        let shown = await until {
            window.traitCollection.userInterfaceStyle == .dark && Self.near(pixel(of: window, x: 160), Self.swiftDarkRed)
        }
        #expect(shown, "collapsed split view: \(pixel(of: window, x: 160))")
        // OG gris: `#767676` (`og-gris.theme.json`).
        model.select(model.catalog.theme(id: "og-gris"))
        #expect(await until { Self.near(pixel(of: window, x: 160), 0x76) }, "OG gris: \(pixel(of: window, x: 160))")
    }

    /// A screen pushed without the modifier keeps the system fill: the modifier of the root does not paint it.
    @Test func aScreenPushedWithoutTheModifierKeepsTheSystemFill() async throws {
        let root = ListRoot(model: themeModel(mode: 1), pushed: true, pushedThemed: false)
        let window = try show(root, size: CGSize(width: 300, height: 600))
        defer { window.isHidden = true }
        #expect(await until { pixel(of: window, x: 150, y: 350) == 255 }, "pushed screen not shown")
        let bottom = bottomPixel(of: window)[0]
        #expect(bottom == 0, "system fill in dark, not the theme's: \(bottom)")
    }
}
