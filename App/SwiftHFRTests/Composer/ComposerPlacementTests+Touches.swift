import UIKit

// Where touches land around the docked bar (#853), apart so the suite's file stays readable (#1194).
extension ComposerPlacementTests {
    /// The bar's top as touches see it: the first point above `textView` where the page takes the touch.
    static func barTop(in window: UIWindow, above textView: UITextView) -> CGFloat {
        let x = window.bounds.midX
        var top = textView.convert(textView.bounds, to: window).minY
        while top > 0, !isInScrollView(touched(in: window, at: CGPoint(x: x, y: top - 1))) { top -= 1 }
        return top
    }

    /// The view a touch at `point` goes to. iOS 26 delivers touches through a hit test of its own, `_hitTestWithContext:`, and there
    /// `hitTest(_:with:)` does not know a SwiftUI `contentShape` that has no gesture: it names the page under the bar where the bar
    /// takes the touch (measured in the app on 26.5, #954: at the same point `UITouch.view` was in the reader's hosting view and
    /// `hitTest` named the web view, and a drag from there did not scroll the page). On iOS 27 `hitTest(_:with:)` names the bar.
    /// The method is private, asked of the root view (the window answers nil); nil if UIKit no longer has it, and then the bar's
    /// top is not found and the test fails.
    static func touched(in window: UIWindow, at point: CGPoint) -> UIView? {
        if #available(iOS 27, *) { return window.hitTest(point, with: nil) }
        typealias MakeContext = @convention(c) (AnyClass, Selector, CGPoint, CGFloat) -> AnyObject?
        let make = NSSelectorFromString("contextWithPoint:radius:")
        let hitTest = NSSelectorFromString("_hitTestWithContext:")
        guard let root = window.rootViewController?.view, root.responds(to: hitTest),
              let type = NSClassFromString("_UIHitTestContext"), let method = class_getClassMethod(type, make) else { return nil }
        let makeContext = unsafeBitCast(method_getImplementation(method), to: MakeContext.self)
        guard let context = makeContext(type, make, root.convert(point, from: window), 0) else { return nil }
        return root.perform(hitTest, with: context)?.takeUnretainedValue() as? UIView
    }

    /// Whether `view` is in the page's scroll view (the editor's own text view does not count).
    static func isInScrollView(_ view: UIView?) -> Bool {
        var current = view
        while let candidate = current {
            if candidate is UIScrollView, !(candidate is UITextView) { return true }
            current = candidate.superview
        }
        return false
    }
}
