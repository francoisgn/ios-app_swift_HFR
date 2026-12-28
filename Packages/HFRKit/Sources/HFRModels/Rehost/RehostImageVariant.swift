// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors and the legacy authors in CREDITS.md

/// Size variant of an uploaded image.
public enum RehostImageVariant: String, Sendable, Codable {
    /// The uploaded image.
    case full
    /// Medium rendition.
    case medium
    /// Thumbnail rendition.
    case mini
}
