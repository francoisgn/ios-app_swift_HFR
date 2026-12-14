import HFRModels
import HFRStorage
import Observation
import SwiftUI

// Port of HFRswift/Swift/AppSettingsView.swift ("Thème" section) and Common.swift (AppThemeResolver, AppThemeStore)
// @ 21173e77. Differences: one appearance picker instead of "Changement de thème" + "Luminosité du thème" (ADR 0013 §8);
// creating the model writes nothing. Legacy's accent hue, dark style and brightness were the Legacy theme's own colours: they
// went with it (#1026); their stored keys are left as they are and no longer read.
/// The "Thème" settings, one instance for the whole app (`SwiftHFRApp` owns it): the appearance (system, light, dark) and the
/// gallery's theme. Each value is read from its keys at creation and written back on every change; `preferredColorScheme` and
/// `appearance` are what the app root applies to every screen and the reader (LOT-121, LOT-188).
@MainActor
@Observable
final class ThemeSettingsModel {
    /// The one appearance picker (ADR 0013 §8), stored under the legacy `auto_theme` and `theme` keys.
    enum Mode: CaseIterable, Hashable {
        /// Follow iOS (`auto_theme` = 3).
        case system
        /// Always light (`auto_theme` = 0, `theme` = 0).
        case light
        /// Always dark (`auto_theme` = 0, `theme` = 1).
        case dark

        /// The label under the mode's tile (#1213).
        var tileTitle: String {
            switch self {
            case .system: "Système"
            case .light: "Clair"
            case .dark: "Sombre"
            }
        }

        /// What VoiceOver says for the mode's tile (#1213).
        var tileAccessibilityLabel: String {
            switch self {
            case .system: "Thème du système"
            case .light: "Thème clair"
            case .dark: "Thème sombre"
            }
        }
    }

    /// System, light or dark.
    var mode: Mode {
        didSet {
            guard mode != oldValue else { return }
            // Legacy setUsesSystemColorScheme / setManualLegacyThemeValue (`Common.swift:358-367`): the manual variant is
            // kept when following iOS.
            switch mode {
            case .system:
                store.set(AutoThemeMode.system, for: SettingKey.autoTheme)
            case .light, .dark:
                store.set(AutoThemeMode.manual, for: SettingKey.autoTheme)
                store.set(mode == .dark ? ThemeVariant.dark : .light, for: SettingKey.manualTheme)
            }
        }
    }
    /// The stored theme id (`theme_id`, LOT-188), as stored. Nil (nothing stored), empty, or an id no bundled theme has (the retired
    /// Legacy theme's `legacy` among them, #1026) reads as the OG theme of the picker: « OG gris » under Sombre, « OG clair »
    /// otherwise, Système included (#1028; the system's scheme is not known here, so only the stored choice counts). Never written
    /// on read: it stays stored until the user picks a theme.
    private(set) var themeID: String?
    /// The stored Swift tint (`theme_tint`, #1027), as stored. Nil (nothing stored) and a value no tint has read as soft violet.
    private(set) var tintValue: String?
    /// The Swift theme's accent tint: the stored one, soft violet when nothing, or nothing a tint matches, is stored.
    var tint: ThemeTint { ThemeTint(storedValue: tintValue) }

    /// Selects `tint` and stores it; it applies to the Swift theme only (`ThemeDefinition.isTintable`) and is kept when another
    /// theme is picked.
    func select(_ tint: ThemeTint) {
        guard tint.rawValue != tintValue else { return }
        tintValue = tint.rawValue
        store.set(tint.rawValue, for: SettingKey.themeTint)
    }
    /// The bundled themes (LOT-188).
    let catalog: ThemeCatalog
    /// The gallery's theme: the stored one, or the OG theme of the picker when nothing, or nothing the catalog has, is stored.
    var theme: ThemeDefinition { catalog.theme(id: themeID, appearanceIsDark: mode == .dark) }

    /// Selects `theme` and stores its id; the default is stored as its id too, so a later default cannot change the user's choice.
    func select(_ theme: ThemeDefinition) {
        guard theme.id != themeID else { return }
        themeID = theme.id
        store.set(theme.id, for: SettingKey.themeID)
    }

    /// The scheme the app forces, or nil to follow iOS (`AppThemeResolver.preferredColorScheme`). A single-variant theme
    /// imposes its own (LOT-188), whatever the picker says.
    var preferredColorScheme: ColorScheme? {
        if let forced = appearance.forcedColorScheme { return forced }
        return switch mode {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
    /// The appearance the app root draws: the user's, with `seasonal` (LOT-166) drawn over it from this model's catalog.
    func appearance(drawing seasonal: SeasonalTheme?) -> ThemeAppearance {
        appearance.applying(seasonal, catalog: catalog)
    }

    /// The scheme the window takes while `appearance` is drawn: the one a single-variant theme imposes (the gallery's, or a
    /// seasonal one such as Noël abusé drawn over it, LOT-166), else `preferredColorScheme`.
    func colorScheme(drawing appearance: ThemeAppearance) -> ColorScheme? {
        appearance.forcedColorScheme ?? preferredColorScheme
    }

    /// The colours every screen and the reader use: the gallery theme's.
    var appearance: ThemeAppearance {
        let selected = self.theme
        var appearance = ThemeAppearance.standard
        appearance.themeVariants = selected.variants(tinted: tint)
        appearance.themeFontDesign = selected.fontDesign
        appearance.themeDecorations = selected.decorations
        appearance.themeListStyle = selected.listStyle
        appearance.themeHeaderTint = selected.readerHeaderTint
        // The stored visibility colours (#937), read on each build so a colour a legacy import or a sync just wrote shows at the next
        // one; a value that does not parse reads as nothing stored (`SettingKey.colorSetting`), never a failure.
        appearance.dayLoveColor = store.value(for: SettingKey.dayLoveColor)
        appearance.nightLoveColor = store.value(for: SettingKey.nightLoveColor)
        appearance.daySuperFavoriteColor = store.value(for: SettingKey.daySuperFavoriteColor)
        appearance.nightSuperFavoriteColor = store.value(for: SettingKey.nightSuperFavoriteColor)
        return appearance
    }

    @ObservationIgnored private let store: any SettingsStore

    /// Reads the current values from `store`; writes nothing. `catalog` is the bundled themes unless a test gives its own.
    init(store: any SettingsStore, catalog: ThemeCatalog = .bundled) {
        self.store = store
        self.catalog = catalog
        themeID = store.value(for: SettingKey.themeID)
        tintValue = store.value(for: SettingKey.themeTint)
        mode = switch store.value(for: SettingKey.autoTheme) {
        case .system: .system
        case .manual: store.value(for: SettingKey.manualTheme) == .dark ? .dark : .light
        }
    }
}

extension View {
    /// One appearance and one accent for every screen, sheets and the reader included (LOT-121). The scheme is set on the
    /// window, as legacy did (`HFRplusAppDelegate.m:392`), so presented sheets and the reader's `WKWebView`
    /// (`prefers-color-scheme`) read the same trait, and nil hands it back to iOS at once. The app root applies it once.
    /// A `seasonal` theme (LOT-166) is drawn over the user's colours without changing them; Noël abusé, a single-variant theme
    /// of the engine, imposes its appearance like a gallery one.
    func appTheme(_ theme: ThemeSettingsModel, seasonal: SeasonalTheme? = nil) -> some View {
        let appearance = theme.appearance(drawing: seasonal)
        let scheme = theme.colorScheme(drawing: appearance)
        return environment(theme)
            .environment(\.themeAppearance, appearance)
            .tint(appearance.accentColor)
            // nil for a theme asking for `default`: no design set (LOT-188); a value change only, never a new structure.
            .fontDesign(appearance.fontDesign)
            .background(WindowStyle(scheme: scheme, tint: appearance.accentUIColor))
    }
}

/// Sets the hosting window's `overrideUserInterfaceStyle` (`.unspecified` follows iOS) and its `tintColor`, which UIKit
/// chrome such as alerts reads, as legacy's app delegate did (`HFRplusAppDelegate.m:368, 392`).
private struct WindowStyle: UIViewRepresentable {
    let scheme: ColorScheme?
    let tint: UIColor

    final class Anchor: UIView {
        var style = UIUserInterfaceStyle.unspecified {
            didSet { apply() }
        }
        var accent: UIColor? {
            didSet { apply() }
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            apply()
        }

        private func apply() {
            guard let window else { return }
            window.overrideUserInterfaceStyle = style
            window.tintColor = accent
        }
    }

    func makeUIView(context: Context) -> Anchor {
        let anchor = Anchor()
        anchor.isUserInteractionEnabled = false
        return anchor
    }

    func updateUIView(_ anchor: Anchor, context: Context) {
        anchor.accent = tint
        anchor.style = switch scheme {
        case .dark: .dark
        case .light: .light
        default: .unspecified
        }
    }
}

extension View {
    /// The dark theme's screen background for the "darker" and "OLED" styles (LOT-122), for the root view of a navigation
    /// container: lists and forms let it show through and the container paints it. The standard style is the system's,
    /// untouched; in light the other styles keep the system's background on stacks (see `AppScreenBackground`).
    /// A container the modifier is not applied to keeps the system's fill (see LOT-122 spec).
    func appScreenBackground() -> some View { modifier(AppScreenBackground()) }
}

private struct AppScreenBackground: ViewModifier {
    @Environment(\.themeAppearance) private var appearance
    @Environment(\.colorScheme) private var scheme

    /// Nothing changes the structure of the wrapped screen: the theme, the style and the appearance only change values, so the
    /// screen keeps its identity and its state (a reader's web view, a composer, a list, and what its stack pushed from it). #1673:
    /// a change between two looks rebuilt the screen, and its stack dropped the screens pushed from it (Réglages › Thème
    /// popped back to Réglages, Réglages back to Plus). The container backgrounds, whose structure does change, are set from a
    /// clear view behind the screen (`ScreenFillCarrier`).
    ///
    /// Standard sets no container background at all: an empty `containerBackground` is not "no modifier", it clears the stack's
    /// own opaque fill (measured). In light a darker or OLED user gets the system's background on stacks; a split column and a
    /// sheet lose their own fill (the iPad sidebar's material, the sheet's shade) there, which no empty or fallback form avoids.
    /// A theme (LOT-188) paints its `background` in both appearances with one dynamic colour; Noël abusé (LOT-166) drawn over
    /// it is a theme too.
    func body(content: Content) -> some View {
        let fill = appearance.screenFill
        let paints = Self.paintsLists(fill, scheme: scheme)
        content
            // `.automatic` and `false` are what no modifier gives: the system's, kept when nothing paints the screen.
            .scrollContentBackground(paints ? .hidden : .automatic)
            .environment(\.screenPaintsLists, paints)
            .background { ScreenFillCarrier(fill: fill, decorations: appearance.themeDecorations, scheme: scheme) }
            // #1120 (operator, 2026-11-18): every screen's top bar sits on Apple's soft scroll-edge effect, set once here because
            // every screen root carries this modifier. Measured: the automatic style draws a hard-edged frosted band 116 pt tall;
            // the soft one fades the content out toward the bar. No custom blur or material (#1070).
            .scrollEdgeEffectStyle(.soft, for: .top)
    }

    /// Whether the screen paints behind its lists, which then hide their own background.
    static func paintsLists(_ fill: ThemeAppearance.ScreenFill, scheme: ColorScheme) -> Bool {
        fill.paintsLists(in: scheme)
    }
}

extension ThemeAppearance.ScreenFill {
    /// Whether the screen paints this fill in `scheme` (the one rule: `AppScreenBackground` and the smiley cells both read it).
    func paintsLists(in scheme: ColorScheme) -> Bool {
        switch self {
        case .theme, .softLight: true
        case .darkOnly: scheme == .dark
        case .system: false
        }
    }
}

/// A `NavigationStack` whose root view carries `appScreenBackground()`.
struct ThemedNavigationStack<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        NavigationStack { content.appScreenBackground() }
    }
}
