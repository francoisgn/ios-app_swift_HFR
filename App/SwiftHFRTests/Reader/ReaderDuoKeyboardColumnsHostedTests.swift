// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

@testable import SwiftHFR
import Testing
import UIKit
import WebKit

/// Operator's device check of #1574 (head 331b7292, iPhone Duo inner screen in portrait, Messages): opening the docked reply
/// composer brought the list column to the front, over the reader, dimmed and no longer scrollable. The keyboard did it: the roots
/// read their orientation from their own frame, which ends at the keyboard; on the inner screen in portrait (1004 × 1427 pt) the
/// keyboard left it wider than tall, so the split took it for landscape and showed the list (`DuoSplitColumns`).
///
/// The simulator's keyboard is the cover screen's (about 300 pt), too short to cross that line on a 1004 × 1427 window, so the
/// window here is a portrait split window that a real keyboard does cross (600 × 800, regular, its bottom on the screen's
/// bottom, where the keyboard rises); landscape (800 × 700) checks nothing moves either. In 500 pt of height the composer on the
/// keyboard covered the whole page, with no point of it left to touch (#954).
@MainActor
@Suite(.serialized)
struct ReaderDuoKeyboardColumnsHostedTests: ReaderWebTesting {
    @Test(.enabled { await TestDevice.isPhone }, arguments: [true, false], DuoComposerHost.Tab.allCases)
    func theColumnsStayAsTheyWereWhenTheKeyboardRises(portrait: Bool, tab: DuoComposerHost.Tab) async throws {
        // The landscape window is wider than the screen: its reader is on the screen, where the keyboard rises, and its list is
        // left of it, out of the reach of UIKit's focus. With the list on the screen the keyboard could fall on iOS 26 (#1185),
        // when an alert of the app behind this window (« Thème de Noël disponible ») had turned the focus system on for the
        // scene: `theEditorKeepsTheKeyboardBesideAListInFocus` holds that defect (#1189).
        let risen = try await raiseTheKeyboard(portrait: portrait, tab: tab, listOnScreen: portrait, focusOn: false)
        defer { risen.close() }
        let window = risen.window
        let page = Self.pageTakesTouches(window)
        let what = "\(portrait ? "portrait" : "landscape") \(tab)"
        print("[1568] keyboard \(what): \(risen.state), columns \(risen.before) -> \(risen.after), page \(page)")
        try #require(risen.raised, "the software keyboard never rose (\(risen.state))")
        #expect(risen.after == risen.before, "\(what): the keyboard changed the split's columns: \(risen.before) -> \(risen.after)")
        #expect(page, "\(what): a touch on the page above the bar does not reach the page")
        #expect(DuoComposerHost.presented(in: window).isEmpty)
    }

    /// #1189, a known defect on iOS 26: with UIKit's focus system on, as a hardware keyboard has it on an iPad, and the list on the
    /// screen, the rising keyboard sends the focus from the editor to a list row, and the editor loses the keyboard. This test
    /// fails once the editor keeps it: drop `withKnownIssue` then. iOS 27.3 kept the keyboard in this placement.
    @Test(.enabled { await TestDevice.isPhone && Self.isIOS26 })
    func theEditorKeepsTheKeyboardBesideAListInFocus() async throws {
        let risen = try await raiseTheKeyboard(portrait: false, tab: .categories, listOnScreen: true, focusOn: true)
        defer { risen.close() }
        print("[1189] \(risen.state)")
        try #require(UIFocusSystem.focusSystem(for: risen.window) != nil, "the focus system is off: nothing is tested")
        withKnownIssue("the editor loses the keyboard to a list row (#1189)") {
            #expect(risen.raised, "\(risen.state)")
        }
    }
}

extension ReaderDuoKeyboardColumnsHostedTests {
    nonisolated private static let isIOS26 = if #available(iOS 27, *) { false } else { true }

    /// A split with its docked composer, once the keyboard was asked for.
    @MainActor
    private struct Risen {
        let window: UIWindow
        /// The split's columns before the reply and after the keyboard.
        let before, after: String
        let raised: Bool
        /// The keyboard, the editor and the focus, for a failure's message.
        let state: String
        let focusOn: Bool

        func close() {
            if focusOn { FocusOverride.set(false, in: window) }
            window.endEditing(true)
            window.isHidden = true
        }
    }

    /// Opens a topic of `tab` in a split window, replies and gives the editor the keyboard. `listOnScreen` puts the window's left
    /// edge on the screen's, its right edge otherwise; `focusOn` turns UIKit's focus system on for the scene.
    private func raiseTheKeyboard(portrait: Bool, tab: DuoComposerHost.Tab, listOnScreen: Bool, focusOn: Bool) async throws -> Risen {
        let hosted = try await DuoComposerHost.open(layout: portrait ? .innerPortrait : .innerLandscape, tab: tab)
        let window = hosted.window
        var opened = false
        defer {
            if !opened {
                if focusOn { FocusOverride.set(false, in: window) }
                window.endEditing(true)
                window.isHidden = true
            }
        }
        let screen = window.screen.bounds
        let size = portrait ? CGSize(width: 600, height: 800) : CGSize(width: 800, height: 700)
        window.frame = CGRect(
            origin: CGPoint(x: listOnScreen ? 0 : screen.maxX - size.width, y: screen.maxY - size.height), size: size
        )
        window.makeKeyAndVisible()
        let split = try #require(DuoComposerHost.split(in: window))
        if focusOn { try #require(FocusOverride.set(true, in: window), "UIKit's focus override is gone") }
        let before = await Self.steadyColumns(split, in: window)
        await hosted.reader.requestReply()
        _ = try await hosted.settledCard()
        // The editor takes the keyboard, as a tap in it does on a device.
        let editor = Self.views(in: window).compactMap { $0 as? UITextView }.first { $0.isEditable && $0.window != nil }
        editor?.becomeFirstResponder()
        let raised = await until({ window.layoutIfNeeded(); return Self.keyboardHeight(window) > 150 }, timeout: .seconds(15))
        let after = await Self.steadyColumns(split, in: window)
        let focus = UIFocusSystem.focusSystem(for: window).map { system in
            "on, in \(system.focusedItem.map { String(describing: type(of: $0)) } ?? "nothing")"
        } ?? "off"
        let state = """
        keyboard \(Self.keyboardHeight(window)), editor \(editor != nil), first responder \(editor?.isFirstResponder == true), \
        focus system \(focus)
        """
        opened = true
        return Risen(window: window, before: before, after: after, raised: raised, state: state, focusOn: focusOn)
    }
}

extension ReaderDuoKeyboardColumnsHostedTests {
    /// The split's columns once they hold still for half a second.
    private static func steadyColumns(_ split: UISplitViewController, in window: UIWindow) async -> String {
        var last = ""
        var steady = 0
        await SwiftHFRTests.until(every: .milliseconds(50), timeout: .seconds(10)) {
            window.layoutIfNeeded()
            let now = DuoComposerHost.columns(split)
            steady = now == last ? steady + 1 : 0
            last = now
            return steady >= 10
        }
        return last
    }

    /// The keyboard's height over the window, as its layout guide has it.
    private static func keyboardHeight(_ window: UIWindow) -> CGFloat {
        window.rootViewController?.view.keyboardLayoutGuide.layoutFrame.height ?? 0
    }

    /// Whether a touch in the middle of the page's visible band (between the bars and the docked composer, the web view's obscured
    /// insets) lands in the page, not in a dimming view or a column over it.
    private static func pageTakesTouches(_ window: UIWindow) -> Bool {
        guard let web = views(in: window).compactMap({ $0 as? WKWebView }).first(where: { $0.window != nil }) else { return false }
        let frame = web.convert(web.bounds, to: window)
        let insets = web.obscuredContentInsets
        let point = CGPoint(x: frame.midX, y: frame.minY + insets.top + (frame.height - insets.top - insets.bottom) / 2)
        guard let hit = TouchDelivery.view(in: window, at: point) else { return false }
        return sequence(first: hit, next: \.superview).contains { $0 === web }
    }

    private static func views(in view: UIView) -> [UIView] { DuoComposerHost.views(in: view) }
}

/// Turns UIKit's focus system on for a window's scene, as an alert does when a hardware keyboard is there. UIKit has no public
/// call for it: this one is the call its alerts make (« Override focusSystemState » in its log).
@MainActor
private enum FocusOverride {
    private static let component = NSSelectorFromString("_focusSystemSceneComponent")
    private static let override = NSSelectorFromString("setOverrideFocusSystemEnabled:withIdentifier:")

    /// Whether UIKit took the call.
    @discardableResult
    static func set(_ isOn: Bool, in window: UIWindow) -> Bool {
        guard let scene = window.windowScene, scene.responds(to: component),
              let target = scene.perform(component)?.takeUnretainedValue() as? NSObject, target.responds(to: override)
        else { return false }
        typealias Call = @convention(c) (NSObject, Selector, Bool, NSString) -> Void
        unsafeBitCast(target.method(for: override), to: Call.self)(target, override, isOn, "SwiftHFRTests")
        return true
    }
}
