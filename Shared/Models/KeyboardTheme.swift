import Foundation

/// Every colour the keyboard draws with, for one appearance.
struct ThemePalette: Codable, Hashable {
    enum Backdrop: String, Codable {
        /// The keyboard area is left clear, so the system's own keyboard material shows through.
        case system
        /// A vertical gradient from `backgroundTop` to `backgroundBottom`.
        case solid
        /// A translucent blur tinted with `backgroundTop`.
        case glass
    }

    var backdrop: Backdrop
    var backgroundTop: RGBAColor
    var backgroundBottom: RGBAColor
    var key: RGBAColor
    var specialKey: RGBAColor
    var text: RGBAColor
    var secondaryText: RGBAColor
    var accent: RGBAColor
    var accentText: RGBAColor
    var border: RGBAColor
    var shadow: RGBAColor
}

struct ThemeMetrics: Codable, Hashable {
    static let cornerRadiusRange = 0.0...20.0
    static let keySpacingRange = 2.0...10.0
    static let fontScaleRange = 0.8...1.35

    var cornerRadius: Double = 9
    var keySpacing: Double = 6
    var fontScale: Double = 1

    var clamped: ThemeMetrics {
        ThemeMetrics(
            cornerRadius: cornerRadius.clamped(to: Self.cornerRadiusRange),
            keySpacing: keySpacing.clamped(to: Self.keySpacingRange),
            fontScale: fontScale.clamped(to: Self.fontScaleRange)
        )
    }
}

/// The user's changes on top of a built-in theme. `nil` means "keep the theme's value".
struct ThemeCustomization: Codable, Hashable {
    var background: RGBAColor?
    var key: RGBAColor?
    var specialKey: RGBAColor?
    var text: RGBAColor?
    var accent: RGBAColor?
    var cornerRadius: Double?
    var keySpacing: Double?
    var fontScale: Double?

    var isEmpty: Bool { self == ThemeCustomization() }
}

struct KeyboardTheme: Identifiable, Hashable {
    let id: String
    let name: String
    let light: ThemePalette
    let dark: ThemePalette
    let metrics: ThemeMetrics
    /// True when the theme looks different in light and dark appearance.
    var isAdaptive: Bool { light != dark }
}

/// A theme with customisation applied and an appearance chosen, ready to draw.
struct ResolvedTheme: Hashable {
    var palette: ThemePalette
    var metrics: ThemeMetrics
    var isDark: Bool

    /// An opaque approximation of what sits behind the keys, used for contrast decisions.
    var opaqueBackground: RGBAColor { Self.opaqueBackground(of: palette, isDark: isDark) }

    /// Roughly the colour of the system keyboard material.
    static func systemBackdrop(isDark: Bool) -> RGBAColor {
        isDark ? RGBAColor(hex: 0x2B2B33) : RGBAColor(hex: 0xD6D9E2)
    }

    private static func opaqueBackground(of palette: ThemePalette, isDark: Bool) -> RGBAColor {
        let system = systemBackdrop(isDark: isDark)
        switch palette.backdrop {
        case .system: return system
        case .glass: return palette.backgroundTop.composited(over: system)
        case .solid:
            return palette.backgroundTop.mixed(with: palette.backgroundBottom, amount: 0.5)
                .composited(over: system)
        }
    }

    init(theme: KeyboardTheme, customization: ThemeCustomization?, isDark: Bool) {
        var palette = isDark ? theme.dark : theme.light
        var metrics = theme.metrics
        if let custom = customization {
            if let background = custom.background {
                palette.backdrop = .solid
                palette.backgroundTop = background
                palette.backgroundBottom = background
            }
            if let key = custom.key { palette.key = key }
            if let special = custom.specialKey { palette.specialKey = special }
            if let text = custom.text { palette.text = text }
            if let accent = custom.accent { palette.accent = accent }
            if let radius = custom.cornerRadius { metrics.cornerRadius = radius }
            if let spacing = custom.keySpacing { metrics.keySpacing = spacing }
            if let scale = custom.fontScale { metrics.fontScale = scale }

            // A user can pick any colours, so make sure the letters stay legible on them.
            let background = Self.opaqueBackground(of: palette, isDark: isDark)
            let key = palette.key.composited(over: background)
            palette.text = palette.text.readable(on: key)
            palette.secondaryText = palette.text.withAlpha(0.65)
            palette.accentText = palette.accentText
                .readable(on: palette.accent.composited(over: background))
        }
        self.palette = palette
        self.metrics = metrics.clamped
        self.isDark = isDark
    }

    /// Text colour for control keys, whose fill can differ a lot from letter keys.
    var specialText: RGBAColor {
        palette.text.readable(on: palette.specialKey.composited(over: opaqueBackground))
    }

    /// Text colour for content placed directly on the keyboard background.
    var backgroundText: RGBAColor { palette.text.readable(on: opaqueBackground) }

    /// Accent colour for icons on the background; falls back to text when it would disappear.
    var backgroundAccent: RGBAColor {
        palette.accent.composited(over: opaqueBackground).contrast(with: opaqueBackground) >= 3
            ? palette.accent : backgroundText
    }
}

/// Which theme is active, and the customisation stored for each theme.
struct ThemeSelection: Codable, Hashable {
    var themeID: String = KeyboardTheme.system.id
    var customizations: [String: ThemeCustomization] = [:]

    var theme: KeyboardTheme { KeyboardTheme.builtIn(id: themeID) }

    func resolved(isDark: Bool) -> ResolvedTheme {
        resolved(theme, isDark: isDark)
    }

    func resolved(_ theme: KeyboardTheme, isDark: Bool) -> ResolvedTheme {
        ResolvedTheme(theme: theme, customization: customizations[theme.id], isDark: isDark)
    }

    mutating func setCustomization(_ customization: ThemeCustomization, for id: String) {
        customizations[id] = customization.isEmpty ? nil : customization
    }

    mutating func resetCustomization(for id: String) {
        customizations[id] = nil
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
