// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

@testable import SwiftHFR
import SwiftUI
import Testing
import UIKit

/// `TouchDelivery` gives one answer on iOS 26 and 27 where `hitTest(_:with:)` gives two (#954).
@MainActor
@Suite(.serialized)
struct TouchDeliveryTests {
    /// A page that scrolls, with a shape that has no gesture over its lower half: in the page's own screen, or over the whole
    /// navigation stack (another hosting view on iOS 26).
    struct Covered: View {
        let overTheStack: Bool
        private var shape: some View { Color.clear.frame(height: 300).contentShape(.rect) }

        var body: some View {
            NavigationStack {
                ScrollView { Color.gray.frame(height: 3_000) }
                    .overlay(alignment: .bottom) { if !overTheStack { shape } }
            }
            .overlay(alignment: .bottom) { if overTheStack { shape } }
        }
    }

    private func window(_ root: UIViewController) throws -> UIWindow {
        let scene = try #require(UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        window.rootViewController = root
        window.isHidden = false
        return window
    }

    private func reachesThePage(_ window: UIWindow, y: CGFloat) -> Bool {
        ComposerPlacementTests.isInScrollView(TouchDelivery.view(in: window, at: CGPoint(x: 195, y: y)))
    }

    @Test(arguments: [false, true])
    func aShapeWithoutAGestureTakesTheTouchFromThePageUnderIt(overTheStack: Bool) async throws {
        let window = try window(UIHostingController(rootView: Covered(overTheStack: overTheStack)))
        defer { window.isHidden = true }
        #expect(await until { reachesThePage(window, y: 300) && !reachesThePage(window, y: 700) },
                "page \(reachesThePage(window, y: 300)), shape \(!reachesThePage(window, y: 700))")
        #expect(TouchDelivery.view(in: window, at: CGPoint(x: 195, y: 700)) != nil)
    }

    /// A hosting view that does not start at the window's origin, as a split's column.
    @Test func theAnswerIsTheOneAtThePointInAnOffsetScreen() async throws {
        let root = UIViewController()
        let host = UIHostingController(rootView: Covered(overTheStack: false))
        root.addChild(host)
        root.view.addSubview(host.view)
        host.didMove(toParent: root)
        let window = try window(root)
        defer { window.isHidden = true }
        root.view.frame = window.bounds
        // The shape is the lower 300 pt of the screen: from 344 to 644 in the window.
        host.view.frame = CGRect(x: 150, y: 44, width: 240, height: 600)
        func reaches(_ y: CGFloat) -> Bool {
            ComposerPlacementTests.isInScrollView(TouchDelivery.view(in: window, at: CGPoint(x: 200, y: y)))
        }
        #expect(await until { reaches(320) && !reaches(400) }, "page \(reaches(320)), shape \(!reaches(400))")
        #expect(TouchDelivery.view(in: window, at: CGPoint(x: 200, y: 400))?.isDescendant(of: host.view) == true)
    }

    /// The view under a sheet's dimming gets nothing, though its own hosting view would answer for it.
    @Test func aSheetTakesTheTouchesOfTheScreenUnderIt() async throws {
        let root = UIHostingController(rootView: ScrollView { Color.gray.frame(height: 3_000) })
        let window = try window(root)
        defer { window.isHidden = true }
        #expect(await until { reachesThePage(window, y: 200) }, "the page is live")
        let sheet = UIHostingController(rootView: Color.red)
        sheet.sheetPresentationController?.detents = [.medium()]
        root.present(sheet, animated: false)
        #expect(await until {
            TouchDelivery.view(in: window, at: CGPoint(x: 195, y: 700))?.isDescendant(of: sheet.view) == true
        }, "the sheet takes the touches on it")
        let dimmed = TouchDelivery.view(in: window, at: CGPoint(x: 195, y: 200))
        #expect(dimmed != nil && dimmed?.isDescendant(of: root.view) == false, "\(String(describing: dimmed))")
    }
}
