// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors and the legacy authors in CREDITS.md

import SwiftUI

// Port of HFRswift/Swift/MessagesView.swift (`toolbarStackIndicatorView`, `toolbarTitleView`) @ 87fe0d1c (`3476-3488`; `3410-3440`
// @ 2fe43da3, `602b900e`). Differences: the capsule is filled and labelled with the app's badge colours (4.5:1, a theme's `unread` /
// `onUnread`), not legacy's palette tint with white text; its sizes follow the app's type scale; the title keeps the system inline
// title's size (legacy sets it in caption2 bold); legacy's loading spinner stays in the reader's own state overlay; the "back to root"
// button legacy dropped at `602b900e` is not ported (#682). #978 adds a tap that opens the page sheet (operator, 2026-12-09, narrowed
// 2026-12-13: legacy's « Page x / y » line under the title is not ported; GAP row through the PR's ledger).
/// The title of a reader a followed link pushed: a capsule with the stack depth, then the topic title.
struct ReaderTitleWithDepth: View {
    let depth: Int
    let title: String

    var body: some View {
        HStack(spacing: 4) {
            ReaderStackDepthCapsule(depth: depth)
            Text(title).scaledFont(.headline).lineLimit(1).truncationMode(.tail)
        }
    }
}

/// The reader's principal toolbar item (#978): the title (with the stack depth capsule of a pushed reader) and a tap that opens the
/// page sheet, the one of « … › Page… » (`askPage` is the same closure). No page line, no glass capsule behind it (as `ScreenTitle`).
/// Always present, as the depth is constant for a reader's life: the bar's items never change identity.
struct ReaderTitleToolbar: ToolbarContent {
    let depth: Int
    let title: String
    let page: ReaderPage?
    /// Whether the page sheet can be opened now: no composer open over the page (#653), no page loading (as « … › Page… »).
    let canChoosePage: Bool
    let askPage: @MainActor () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            BarTitle(
                title: title, depth: depth,
                action: ReaderTitleLine.offersPageChoice(page: page, allowed: canChoosePage) ? askPage : nil,
                actionHint: ReaderTitleLine.actionHint
            )
        }
        .sharedBackgroundVisibility(.hidden)
    }
}

/// The reader title's page rules.
enum ReaderTitleLine {
    /// VoiceOver's hint and named action of the title when it opens the page sheet.
    static let actionHint = "Choisir une page"

    /// A tap on the title opens the page sheet (operator, 2026-12-09, #978) when there is a page to choose, as « … › Page… ».
    static func offersPageChoice(page: ReaderPage?, allowed: Bool) -> Bool {
        allowed && (page.map { $0.maxPage > 1 } ?? false)
    }
}

/// The small capsule « ‹ N », shown from depth 1.
struct ReaderStackDepthCapsule: View {
    let depth: Int
    @Environment(\.themeAppearance) private var appearance

    /// What VoiceOver says for `depth`; nil when no capsule shows (legacy `"\(navigationDepth) affichage de messages empilé"`).
    static func accessibilityLabel(depth: Int) -> String? {
        depth > 0 ? "\(depth) affichage de messages empilé" : nil
    }

    var body: some View {
        if let label = Self.accessibilityLabel(depth: depth) {
            let fill = appearance.themeColor(\.unread).map { Color(uiColor: $0) } ?? AccessibleColors.color(.badgeFill)
            let onFill = appearance.themeColor(\.onUnread).map { Color(uiColor: $0) } ?? AccessibleColors.color(.badgeText)
            HStack(spacing: 2) {
                Image(systemName: "chevron.backward").imageScale(.small).fontWeight(.bold)
                Text("\(depth)").fontWeight(.bold).monospacedDigit()
            }
            .scaledFont(.caption2)
            .foregroundStyle(onFill)
            .padding(.horizontal, 6).padding(.vertical, 1)
            .background(fill, in: Capsule())
            .accessibilityLabel(label)
        }
    }
}
