import HFRModels
import HFRStorage
@testable import SwiftHFR
import SwiftUI
import Testing

/// #937: the stored « love » and super-favourite colours (`theme_{day,night}_color_{love,superfavori}`) reach the reader page and the
/// super favourite's row pill; nothing stored, or a value that does not parse, keeps the defaults.
@MainActor
struct StoredVisibilityColoursTests {
    private func model(_ stored: [String: SettingRawValue] = [:]) throws -> ThemeSettingsModel {
        ThemeSettingsModel(store: InMemorySettingsStore(stored), catalog: try ThemeFixtures.catalog())
    }

    private func variables(_ appearance: ThemeAppearance) -> [String: String] {
        Dictionary(uniqueKeysWithValues: appearance.readerVariables.map { ($0.name, $0.value) })
    }

    // MARK: Reader

    @Test func nothingStoredSendsNoLoveVariableAndTheScriptTakesThemOff() throws {
        let appearance = try model().appearance
        #expect(variables(appearance).keys.allSatisfy { !$0.hasPrefix("--app-love") })
        for name in ThemeAppearance.loveVariableNames {
            #expect(appearance.readerScript.contains("s.removeProperty('\(name)');"), "\(name)")
        }
    }

    @Test func aStoredDayAndNightLoveColourReachesThePageWithItsBorder() throws {
        let appearance = try model([
            "theme_day_color_love": .string("{0.200, 0.400, 0.600, 1.000}"),
            "theme_night_color_love": .string("{0.100, 0.000, 0.000, 1.000}")
        ]).appearance
        let page = variables(appearance)
        #expect(page["--app-love-light"] == "rgb(51, 102, 153)")
        #expect(page["--app-love-dark"] == "rgb(26, 0, 0)")
        // The border is the colour's hue at full saturation and brightness: hue 0.583 for the first, red for the second.
        #expect(page["--app-love-border-light"] == "rgb(0, 128, 255)")
        #expect(page["--app-love-border-dark"] == "rgb(255, 0, 0)")
        #expect(ThemeAppearance.loveVariableNames.allSatisfy { page[$0] != nil })
        #expect(!appearance.readerScript.contains("removeProperty('--app-love"))
        #expect(appearance.readerScript.contains("setProperty('--app-love-light', 'rgb(51, 102, 153)')"))
    }

    @Test func aVariantWithNothingStoredKeepsItsDefaultAndIsTakenOffThePage() throws {
        let appearance = try model(["theme_night_color_love": .string("{0.100, 0.000, 0.000, 1.000}")]).appearance
        let page = variables(appearance)
        #expect(page["--app-love-light"] == nil && page["--app-love-border-light"] == nil)
        #expect(page["--app-love-dark"] != nil)
        #expect(appearance.readerScript.contains("removeProperty('--app-love-light')"))
        #expect(!appearance.readerScript.contains("removeProperty('--app-love-dark')"))
    }

    @Test(arguments: ["", "pink", "{1, 2, 3}", "{a, b, c, d}", "{0.1, 0.2, 0.3, nan}", "0.1, 0.2, 0.3, 1"])
    func anUnreadableStoredValueIsIgnored(value: String) throws {
        let appearance = try model([
            "theme_day_color_love": .string(value), "theme_night_color_superfavori": .string(value)
        ]).appearance
        #expect(appearance.dayLoveColor == nil && appearance.nightSuperFavoriteColor == nil)
        #expect(variables(appearance).keys.allSatisfy { !$0.hasPrefix("--app-love") })
    }

    @Test func aStoredValueOfAnotherTypeIsIgnored() throws {
        let appearance = try model(["theme_day_color_love": .int(3), "theme_day_color_superfavori": .bool(true)]).appearance
        #expect(appearance.dayLoveColor == nil && appearance.daySuperFavoriteColor == nil)
    }

    @Test func outOfRangeComponentsAreClampedNotACrash() throws {
        let appearance = try model(["theme_day_color_love": .string("{9.000, -2.000, 0.500, 1.000}")]).appearance
        #expect(variables(appearance)["--app-love-light"] == "rgb(255, 0, 128)")
    }

    @Test func theLoveColourReachesEveryGalleryTheme() throws {
        // The theme's tokens never set --love: a stored colour tints under any theme, and the model sends it with one too.
        let appearance = try model(["theme_day_color_love": .string("{0.200, 0.400, 0.600, 1.000}")]).appearance
        #expect(appearance.themeVariants != nil)
        #expect(variables(appearance)["--app-love-light"] != nil)
    }

    @Test func theStylesheetReadsTheVariablesWithTheDefaultsAsFallbacks() throws {
        let css = try String(contentsOf: URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "SwiftHFR/Reader/Resources/reader.css"), encoding: .utf8)
        #expect(css.contains("--love: var(--app-love-light, #ffe6f5);"))
        #expect(css.contains("--love-border: var(--app-love-border-light, #ff0099);"))
        #expect(css.contains("--love: var(--app-love-dark, #4d0831);"))
        #expect(css.contains("--love-border: var(--app-love-border-dark, #ff0099);"))
    }

    // MARK: Super favourite row

    @Test func aStoredSuperFavouriteColourIsTheSuperFavouritePillsFillPerVariant() throws {
        let appearance = try model([
            "theme_day_color_superfavori": .string("{1.000, 0.900, 0.500, 1.000}"),
            "theme_night_color_superfavori": .string("{0.200, 0.150, 0.000, 1.000}")
        ]).appearance
        let tint = RowTint(isSuperFavorite: true)
        #expect(appearance.superFavoriteColor(dark: false) == ThemeColor(red: 1, green: 0.9, blue: 0.5))
        #expect(appearance.superFavoriteColor(dark: true) == ThemeColor(red: 0.2, green: 0.15, blue: 0))
        // The pill reads the colour of the variant it is drawn in; only a super favourite's pill does.
        #expect(tint.storedFill(appearance: appearance, scheme: .light) == appearance.daySuperFavoriteColor)
        #expect(tint.storedFill(appearance: appearance, scheme: .dark) == appearance.nightSuperFavoriteColor)
        #expect(RowTint().storedFill(appearance: appearance, scheme: .light) == nil)
    }

    @Test func withNothingStoredThePillKeepsTheDefaultTint() throws {
        let appearance = try model().appearance
        #expect(RowTint(isSuperFavorite: true).storedFill(appearance: appearance, scheme: .light) == nil)
        #expect(RowTint(isSuperFavorite: true).storedFill(appearance: appearance, scheme: .dark) == nil)
    }

    @Test func onlyTheSuperFavouritesRowTintAsksForTheStoredColour() throws {
        let topic = TopicSummary(
            topicID: TopicID(category: .privateMessages, topic: 3_207_033), title: "subject",
            path: "/forum2.php?config=hfr.inc&cat=1&post=1", pageCount: 1, flag: .blue, flagPath: "/user/delflag.php?topic=1",
            currentPage: nil, isPoll: false
        )
        #expect(try #require(TopicListView.rowTint(topic: topic, isSuperFavorite: true)).isSuperFavorite)
        #expect(try !#require(TopicListView.rowTint(topic: topic, isSuperFavorite: false)).isSuperFavorite)
    }
}
