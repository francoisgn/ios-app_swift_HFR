// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import UIKit

/// Where the three columns of a hosted split view are, for the pixel checks (#954). A fixed point is no column: on iOS 26 the
/// sidebar is a panel that floats over the content column, clear of the window's edges, and the system draws a band around it (a
/// shadow in light, a glow in dark: a split with no code of the app has the same); and an iPhone's window, however wide, may show
/// the split collapsed to one column (iOS 27), where any point is the same column.
@MainActor
enum SplitColumns {
    /// Lays the split out in columns whatever the device, as an iPad does. Before the window shows. The size classes alone are not
    /// enough on iOS 27: with an iPhone's idiom the split then shows its detail column only (measured, 27.3).
    static func expand(_ root: UIViewController) {
        root.traitOverrides.userInterfaceIdiom = .pad
        root.traitOverrides.horizontalSizeClass = .regular
        root.traitOverrides.verticalSizeClass = .regular
    }

    /// A point of the sidebar, of the content and of the detail column, in this order: the middle of what the column shows (its safe
    /// area: the content column runs under the sidebar on iOS 26), 20 pt above its bottom. Empty while the three are not on screen.
    static func points(in window: UIWindow) -> [CGPoint] {
        guard let split = split(under: window.rootViewController), !split.isCollapsed else { return [] }
        let points = [UISplitViewController.Column.primary, .supplementary, .secondary].compactMap { column -> CGPoint? in
            guard let view = split.viewController(for: column)?.viewIfLoaded, view.window === window else { return nil }
            let shown = view.convert(view.safeAreaLayoutGuide.layoutFrame, to: window)
            guard shown.width > 100 else { return nil }
            return CGPoint(x: shown.midX, y: view.convert(view.bounds, to: window).maxY - 20)
        }
        // Three columns side by side, or none.
        guard points.count == 3, points[0].x < points[1].x, points[1].x < points[2].x else { return [] }
        return points
    }

    private static func split(under controller: UIViewController?) -> UISplitViewController? {
        guard let controller else { return nil }
        if let split = controller as? UISplitViewController { return split }
        return controller.children.lazy.compactMap { split(under: $0) }.first
    }
}
