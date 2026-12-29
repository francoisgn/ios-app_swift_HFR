// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
// Logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn

/// The `embedded_videos` setting: how video links are shown. Raw values are the legacy defaults strings.
public enum EmbeddedVideosMode: String, Sendable, Codable, CaseIterable {
    /// Links only.
    case never = "no"
    /// Inline player only.
    case inlinePlayer = "yes"
    /// Inline player and the link.
    case playerAndLink = "both"
}
