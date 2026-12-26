import XCTest
@testable import KeyZonee

final class ThemeTests: XCTestCase {
    func testBuiltInThemesAreCompleteAndUnique() {
        XCTAssertEqual(KeyboardTheme.all.map(\.name),
                       ["System", "Light", "Dark", "Midnight", "Glass", "Ocean", "Purple", "AMOLED"])
        XCTAssertEqual(Set(KeyboardTheme.all.map(\.id)).count, KeyboardTheme.all.count)
    }

    func testSelectionSurvivesEncoding() throws {
        var selection = ThemeSelection(themeID: "ocean")
        selection.setCustomization(ThemeCustomization(
            background: RGBAColor(hex: 0x112233), accent: RGBAColor(hex: 0xFF8800, alpha: 0.5),
            cornerRadius: 4, fontScale: 1.2), for: "ocean")
        let decoded = try JSONDecoder().decode(ThemeSelection.self, from: JSONEncoder().encode(selection))
        XCTAssertEqual(decoded, selection)
        XCTAssertEqual(decoded.resolved(isDark: true), selection.resolved(isDark: true))
    }

    func testUnknownThemeFallsBackToSystem() {
        XCTAssertEqual(ThemeSelection(themeID: "removed").theme, .system)
    }

    func testCustomizationOverridesOnlyWhatWasSet() {
        var selection = ThemeSelection(themeID: "dark")
        selection.setCustomization(ThemeCustomization(key: RGBAColor(hex: 0x202040), keySpacing: 8), for: "dark")
        let resolved = selection.resolved(isDark: true)
        XCTAssertEqual(resolved.palette.key, RGBAColor(hex: 0x202040))
        XCTAssertEqual(resolved.metrics.keySpacing, 8)
        XCTAssertEqual(resolved.palette.specialKey, KeyboardTheme.dark.dark.specialKey)
        XCTAssertEqual(resolved.metrics.cornerRadius, KeyboardTheme.dark.metrics.cornerRadius)
    }

    func testResetRestoresTheBuiltInTheme() {
        var selection = ThemeSelection(themeID: "purple")
        selection.setCustomization(ThemeCustomization(cornerRadius: 1), for: "purple")
        selection.resetCustomization(for: "purple")
        XCTAssertEqual(selection, ThemeSelection(themeID: "purple"))
        selection.setCustomization(ThemeCustomization(), for: "purple")
        XCTAssertTrue(selection.customizations.isEmpty)
    }

    func testOutOfRangeMetricsAreClamped() {
        let theme = ResolvedTheme(theme: .light, customization: ThemeCustomization(
            cornerRadius: 500, keySpacing: -3, fontScale: 9), isDark: false)
        XCTAssertEqual(theme.metrics.cornerRadius, ThemeMetrics.cornerRadiusRange.upperBound)
        XCTAssertEqual(theme.metrics.keySpacing, ThemeMetrics.keySpacingRange.lowerBound)
        XCTAssertEqual(theme.metrics.fontScale, ThemeMetrics.fontScaleRange.upperBound)
    }

    func testBuiltInThemesMeetContrastRequirements() {
        for theme in KeyboardTheme.all {
            for isDark in [false, true] {
                let resolved = ResolvedTheme(theme: theme, customization: nil, isDark: isDark)
                let background = resolved.opaqueBackground
                let label = "\(theme.name) \(isDark ? "dark" : "light")"
                func contrast(_ text: RGBAColor, on fill: RGBAColor) -> Double {
                    let surface = fill.composited(over: background)
                    return text.composited(over: surface).contrast(with: surface)
                }
                XCTAssertGreaterThanOrEqual(contrast(resolved.palette.text, on: resolved.palette.key), 4.5, label)
                XCTAssertGreaterThanOrEqual(contrast(resolved.specialText, on: resolved.palette.specialKey), 4.5, label)
                XCTAssertGreaterThanOrEqual(contrast(resolved.palette.accentText, on: resolved.palette.accent), 4.5, label)
                XCTAssertGreaterThanOrEqual(contrast(resolved.backgroundText, on: .clear), 4.5, label)
                XCTAssertGreaterThanOrEqual(contrast(resolved.backgroundAccent, on: .clear), 3, label)
            }
        }
    }

    func testUnreadableCustomTextIsReplaced() {
        let resolved = ResolvedTheme(theme: .light, customization: ThemeCustomization(
            key: .white, text: RGBAColor(hex: 0xFAFAFA)), isDark: false)
        XCTAssertEqual(resolved.palette.text, .black)
    }

    func testColorMath() {
        XCTAssertEqual(RGBAColor.white.contrast(with: .black), 21, accuracy: 0.01)
        XCTAssertEqual(RGBAColor(hex: 0x000000, alpha: 0.5).composited(over: .white).red, 0.5, accuracy: 0.001)
        XCTAssertEqual(RGBAColor(hex: 0x6C3BD1).red, Double(0x6C) / 255, accuracy: 0.0001)
    }
}
