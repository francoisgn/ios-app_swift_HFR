// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors and the legacy authors in CREDITS.md

import HFRModels

extension StartupScreen {
    /// Picker label (legacy `startupTabOptions`, `AppSettingsView.swift:134-138`).
    var title: String {
        switch self {
        case .categories: "Tab Catégories"
        case .favorites: "Tab Favoris"
        case .messages: "Tab Messages"
        }
    }
}
