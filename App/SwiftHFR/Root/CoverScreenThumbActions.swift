// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
// UI and logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn

import SwiftUI

// Port of HFRswift/Swift/CoverScreenThumbActions.swift (`refreshToolbarPlacement`, `coverScreenBottomBackButton`, `:1-35`) and
// HFRswift/Swift/MainToolbar.swift (`MainToolbarContent`, the « Actualiser » item, `:46-58`) @ 87fe0d1c. Differences (GAP-713,
// LOT-147, #1558): nothing of it is ported but the question « is this the cover screen? ». No list has an « Actualiser » button in
// SwiftHFR (a pull refreshes it, #1206, #1239), and no pushed screen has a « Retour » of its own on the cover screen either: the
// system back button already heads the column, and a second « ‹ » sat right on « Page précédente » on a topic (device check,
// operator, 2026-11-30, #1558; the lists' one was removed with it).
extension PhoneDisplayKind {
    /// Whether the screen's toolbar items are laid out for the cover screen's column, where only the bottom is within thumb reach
    /// (`PhoneDisplayPolicy.placesThumbActionsAtBottom`; read by `AccountMenuButton.placement(on:)`).
    var placesThumbActionsAtBottom: Bool {
        PhoneDisplayPolicy.placesThumbActionsAtBottom(kind: self)
    }
}
