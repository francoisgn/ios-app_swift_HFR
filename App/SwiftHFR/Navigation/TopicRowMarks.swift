// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
// UI and logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn

import SwiftUI

// Port of HFRswift/Swift/Common.swift (pin Image :3611-3616, unread capsule Text :3629-3638) @ 87fe0d1c. Differences: drawn in the
// theme's tokens (#1848); legacy's own pin and capsule colours were the Legacy theme's, and went with it (#1026, ADR 0017 C1).
/// The unread-pages capsule of a topic row: the shared `BadgeCapsule` (a theme's `unread` and `onUnread`, else the #646 contrast
/// colours).
struct UnreadPagesCapsule: View {
    let text: String
    /// Legacy's `isVisited`: the row is not drawn bold. Kept for the call site; the badge does not change with it.
    let isVisited: Bool

    var body: some View {
        BadgeCapsule(text: text, isBold: true)
    }
}

/// The pinned-topic icon of a topic row: the theme's `pin` token, else its fixed colour per appearance, 3:1 on its rows (#1848).
struct PinnedTopicIcon: View {
    @Environment(\.themeAppearance) private var appearance

    var body: some View {
        Image(systemName: "pin.fill")
            .foregroundStyle(appearance.themePin.map { Color(uiColor: $0) } ?? Color(uiColor: .systemOrange))
            .accessibilityLabel("Post-it")
    }
}
