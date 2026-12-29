// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors

import HFRModels
import HFRStorage
import SwiftUI

// Port of none @ 87fe0d1c: legacy had an accent hue slider that belonged to the Legacy theme and went with it (#1026); this
// is new (#1027, ADR 0017 C2): four fixed tints, no free colour.
/// The tint rows of Réglages › Thème, shown under the Swift theme only (`ThemeDefinition.isTintable`): soft violet (today's
/// accent), soft navy blue, soft cyan blue and soft green, each a dot in the tint's colour for the appearance shown, its name
/// and a check mark on the chosen one. The choice is stored under `theme_tint` and kept when another theme is picked.
struct ThemeTintPicker: View {
    @Environment(ThemeSettingsModel.self) private var theme
    @Environment(\.colorScheme) private var scheme

    /// The tint's accent in the appearance shown.
    private func dotColor(of tint: ThemeTint) -> Color {
        let accent: ThemeRGB = tint.colors(inLight: scheme == .light).accent
        return Color(uiColor: ThemeColor(rgb: accent).uiColor)
    }

    var body: some View {
        ThemedSection("Teinte") {
            ForEach(ThemeTint.allCases, id: \.self) { tint in
                Button { theme.select(tint) } label: {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(dotColor(of: tint))
                            .frame(width: 22, height: 22)
                            .overlay { Circle().strokeBorder(.separator, lineWidth: 1) }
                        Text(tint.title).foregroundStyle(.primary)
                        Spacer(minLength: 0)
                        if tint == theme.tint {
                            Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(.tint)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tint.title)
                .accessibilityAddTraits(tint == theme.tint ? .isSelected : [])
            }
        } footer: {
            Text("La teinte s’applique au thème Swift ; les autres thèmes gardent leur accent.")
        }
    }
}
