// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import Testing
import UIKit

/// Which view a touch goes to (#954). On iOS 26 `hitTest(_:with:)` does not say it for what SwiftUI draws without a gesture (a
/// `contentShape`, a plain fill): it names the UIKit view under it, where the real touch goes to SwiftUI (measured in the app on
/// 26.5, on the docked composer's bar: `UITouch.view` was in the reader's hosting view, `hitTest` named the web view, and a drag from
/// there did not scroll the page). SwiftUI's hosting views answer for real touches through `_hitTestWithContext:`; UIKit's own views
/// answer nil there. On iOS 27 `hitTest(_:with:)` names the right view (measured on 27.3).
@MainActor
enum TouchDelivery {
    /// The view a touch at `point`, in `window`'s coordinates, goes to.
    static func view(in window: UIWindow, at point: CGPoint) -> UIView? {
        let hit = window.hitTest(point, with: nil)
        if #available(iOS 27, *) { return hit }
        guard let hit else { return nil }
        // The hosting views around what `hitTest` names, from the outside in: the first one that keeps the touch for something
        // outside the next one decides. A sheet or a dimming view is found by `hitTest`, and no hosting view is around it.
        var chain = Array(sequence(first: hit, next: \.superview)).reversed().compactMap { view in
            answer(of: view, at: point).map { (view: view, answer: $0) }
        }[...]
        while let outer = chain.popFirst() {
            guard let inner = chain.first, outer.answer.isDescendant(of: inner.view) else { return outer.answer }
        }
        return hit
    }

    private typealias MakeContext = @convention(c) (AnyClass, Selector, CGPoint, CGFloat) -> AnyObject?
    private static let make = NSSelectorFromString("contextWithPoint:radius:")
    private static let ask = NSSelectorFromString("_hitTestWithContext:")
    /// The test that already reported the missing method: once per test, not once per point.
    private static var reported: Test.ID?

    /// What `view` answers for a real touch at `point`, nil for a UIKit view. The point is the window's, whatever the view's place
    /// (measured on 26.5 on a split's columns: in the view's own coordinates each answer was off by the column's origin). The
    /// method and its context are private: their signatures are read first, so a system that changed them fails the test by name
    /// instead of crashing it.
    private static func answer(of view: UIView, at point: CGPoint) -> UIView? {
        guard let type = NSClassFromString("_UIHitTestContext"), let factory = class_getClassMethod(type, make),
              let method = class_getInstanceMethod(object_getClass(view), ask),
              signature(factory) == "@@:{CGPoint=dd}d", signature(method) == "@@:@" else {
            if reported == nil || reported != Test.current?.id {
                reported = Test.current?.id
                Issue.record("iOS 26's hit test of real touches (`_hitTestWithContext:`) is gone or changed: see TouchDelivery")
            }
            return nil
        }
        let makeContext = unsafeBitCast(method_getImplementation(factory), to: MakeContext.self)
        guard let context = makeContext(type, make, point, 0) else { return nil }
        return view.perform(ask, with: context)?.takeUnretainedValue() as? UIView
    }

    /// The method's types without the stack offsets between them, which depend on the architecture.
    private static func signature(_ method: Method) -> String {
        guard let types = method_getTypeEncoding(method) else { return "" }
        return String(cString: types).filter { !$0.isNumber }
    }
}
