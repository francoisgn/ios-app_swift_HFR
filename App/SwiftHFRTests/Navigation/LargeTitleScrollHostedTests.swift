// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

@testable import SwiftHFR
import SwiftUI
import Testing
import UIKit

/// The large title of a main screen leaving and coming back in a real list (#1142). On iOS 26 `LargeTitleScrollTracking` works it out
/// from the scroll offset and a measured constant, `titleTop`: these tests hold that constant to where the system really puts the title.
@MainActor
@Suite(.serialized)
struct LargeTitleScrollHostedTests {
    /// A main screen as the app builds one: the large title, then rows, under a navigation bar.
    private struct Screen: View {
        let spacing: ListSectionSpacing
        let visibility: TitleVisibility

        var body: some View {
            NavigationStack {
                List {
                    ScreenLargeTitle(title: "Titre", visibility: visibility)
                    Section { ForEach(0..<60, id: \.self) { Text(verbatim: "Ligne \($0)").frame(height: 44) } }
                }
                .listStyle(.insetGrouped)
                .listSectionSpacing(spacing)
                .screenTitle("Titre", style: .largeThenInline, visibility: visibility)
            }
        }
    }

    /// iOS 27 has the row's own report (`LargeTitleReport`): these tests are skipped there, not passed.
    nonisolated private static var isIOS26: Bool {
        if #available(iOS 27, *) { false } else { true }
    }

    /// The section spacing the main screens set (`ListDensity`, Réglages): the system's and the tightest compact one.
    nonisolated private static let spacings = ["system", "compact"]

    private static func spacing(_ name: String) -> ListSectionSpacing { name == "compact" ? .custom(6) : .default }

    private struct Hosted {
        let window: UIWindow
        let list: UICollectionView
        /// The content offset at rest, with the large title under the bar.
        let top: CGFloat
        /// The large title's own frame in the window at rest (its text, not its row).
        let title: CGRect
        /// Where the navigation bar ends in the window.
        let barBottom: CGFloat
    }

    private static func collectionView(in view: UIView) -> UICollectionView? {
        view as? UICollectionView ?? view.subviews.lazy.compactMap { collectionView(in: $0) }.first
    }

    /// The screen in a shown window (hide it when done), once its title is laid out.
    private func host(_ spacing: String, size: DynamicTypeSize, visibility: TitleVisibility) async throws -> Hosted {
        let scene = try #require(UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        let screen = Screen(spacing: Self.spacing(spacing), visibility: visibility).dynamicTypeSize(size)
        window.rootViewController = UIHostingController(rootView: screen)
        window.isHidden = false
        var list: UICollectionView?
        var title = CGRect.zero
        let ready = await until(every: .milliseconds(50)) {
            window.layoutIfNeeded()
            list = Self.collectionView(in: window)
            guard let list, list.visibleCells.count > 5, let row = list.cellForItem(at: IndexPath(item: 0, section: 0)),
                  let text = HostedAccessibility.elements(under: row).first(where: { $0.accessibilityLabel == "Titre" })
            else { return false }
            title = window.convert(text.accessibilityFrame, from: nil)
            return title.height > 0
        }
        guard ready, let list else {
            window.isHidden = true
            throw TitleNotShown()
        }
        return Hosted(
            window: window, list: list, top: list.contentOffset.y, title: title,
            barBottom: list.convert(list.bounds, to: window).minY + list.adjustedContentInset.top
        )
    }

    private struct TitleNotShown: Error {}

    private func scroll(_ hosted: Hosted, by distance: CGFloat) {
        hosted.list.setContentOffset(CGPoint(x: 0, y: hosted.top + distance), animated: false)
        hosted.window.layoutIfNeeded()
    }

    /// On iOS 26 the bar takes the title over when half of the large one is under it, at both section spacings and text sizes:
    /// 6 pt before, the large title still counts as shown; 6 pt after, it does not. Fails if `titleTop` is wrong by 6 pt or more.
    @Test(.enabled(if: isIOS26), arguments: spacings, [DynamicTypeSize.large, .accessibility5])
    func theBarTakesOverWhenHalfOfTheLargeTitleIsGone(spacing: String, size: DynamicTypeSize) async throws {
        HostedAccessibility.beginAutomation()
        defer { HostedAccessibility.endAutomation() }
        let visibility = TitleVisibility()
        let hosted = try await host(spacing, size: size, visibility: visibility)
        defer { hosted.window.isHidden = true }
        let half = hosted.title.midY - hosted.barBottom
        #expect(half > 0, "the title starts under the bar: \(hosted.title), bar \(hosted.barBottom)")

        scroll(hosted, by: half + 6)
        #expect(await until { !visibility.isHeaderVisible }, "gone at \(half + 6), title \(hosted.title), bar \(hosted.barBottom)")
        scroll(hosted, by: half - 6)
        #expect(await until { visibility.isHeaderVisible }, "back at \(half - 6), title \(hosted.title), bar \(hosted.barBottom)")
    }

    /// A jump far down and back in one step, as a restored position or a tap on the status bar does: the row may leave without a
    /// single frame on its way out. iOS 26 only: on 27.3 the row's own report misses that jump (measured, left as it was by #1142).
    @Test(.enabled(if: isIOS26))
    func aJumpPastTheLargeTitleAndBackIsSeen() async throws {
        HostedAccessibility.beginAutomation()
        defer { HostedAccessibility.endAutomation() }
        let visibility = TitleVisibility()
        let hosted = try await host("system", size: .large, visibility: visibility)
        defer { hosted.window.isHidden = true }
        #expect(visibility.isHeaderVisible)
        scroll(hosted, by: 1_500)
        #expect(await until { !visibility.isHeaderVisible }, "gone after a jump")
        scroll(hosted, by: 0)
        #expect(await until { visibility.isHeaderVisible }, "back after a jump")
    }
}
