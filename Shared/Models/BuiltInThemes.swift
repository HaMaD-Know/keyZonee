import Foundation

extension KeyboardTheme {
    static let all: [KeyboardTheme] = [system, light, dark, midnight, glass, ocean, purple, amoled]

    static func builtIn(id: String) -> KeyboardTheme {
        all.first { $0.id == id } ?? system
    }

    private init(id: String, name: String, palette: ThemePalette, metrics: ThemeMetrics = ThemeMetrics()) {
        self.init(id: id, name: name, light: palette, dark: palette, metrics: metrics)
    }

    static let system = KeyboardTheme(
        id: "system",
        name: "System",
        light: ThemePalette(
            backdrop: .system,
            backgroundTop: .clear, backgroundBottom: .clear,
            key: .white,
            specialKey: RGBAColor(hex: 0xB9BED0),
            text: RGBAColor(hex: 0x15152B),
            secondaryText: RGBAColor(hex: 0x15152B, alpha: 0.6),
            accent: RGBAColor(hex: 0x5746E8), accentText: .white,
            border: .clear, shadow: RGBAColor(hex: 0x1B1B3A, alpha: 0.28)
        ),
        dark: ThemePalette(
            backdrop: .system,
            backgroundTop: .clear, backgroundBottom: .clear,
            key: RGBAColor(hex: 0x5C5C69),
            specialKey: RGBAColor(hex: 0x3D3D49),
            text: .white,
            secondaryText: RGBAColor(hex: 0xFFFFFF, alpha: 0.7),
            accent: RGBAColor(hex: 0x9C8FFF), accentText: RGBAColor(hex: 0x15102E),
            border: .clear, shadow: RGBAColor(hex: 0x000000, alpha: 0.4)
        ),
        metrics: ThemeMetrics()
    )

    static let light = KeyboardTheme(id: "light", name: "Light", palette: ThemePalette(
        backdrop: .solid,
        backgroundTop: RGBAColor(hex: 0xF3F4FB), backgroundBottom: RGBAColor(hex: 0xE6E8F5),
        key: .white,
        specialKey: RGBAColor(hex: 0xD3D7EC),
        text: RGBAColor(hex: 0x1C1B33),
        secondaryText: RGBAColor(hex: 0x1C1B33, alpha: 0.6),
        accent: RGBAColor(hex: 0x4F56E5), accentText: .white,
        border: .clear, shadow: RGBAColor(hex: 0x2A2A55, alpha: 0.22)
    ))

    static let dark = KeyboardTheme(id: "dark", name: "Dark", palette: ThemePalette(
        backdrop: .solid,
        backgroundTop: RGBAColor(hex: 0x1C1C26), backgroundBottom: RGBAColor(hex: 0x15151D),
        key: RGBAColor(hex: 0x3A3A48),
        specialKey: RGBAColor(hex: 0x272731),
        text: RGBAColor(hex: 0xF5F5FA),
        secondaryText: RGBAColor(hex: 0xF5F5FA, alpha: 0.65),
        accent: RGBAColor(hex: 0x8F88FF), accentText: RGBAColor(hex: 0x12102A),
        border: .clear, shadow: RGBAColor(hex: 0x000000, alpha: 0.45)
    ))

    static let midnight = KeyboardTheme(id: "midnight", name: "Midnight", palette: ThemePalette(
        backdrop: .solid,
        backgroundTop: RGBAColor(hex: 0x141A42), backgroundBottom: RGBAColor(hex: 0x090D26),
        key: RGBAColor(hex: 0x263066),
        specialKey: RGBAColor(hex: 0x181F49),
        text: RGBAColor(hex: 0xE9EDFF),
        secondaryText: RGBAColor(hex: 0xE9EDFF, alpha: 0.65),
        accent: RGBAColor(hex: 0x7F9BFF), accentText: RGBAColor(hex: 0x0A0E28),
        border: RGBAColor(hex: 0x7F9BFF, alpha: 0.16), shadow: RGBAColor(hex: 0x000000, alpha: 0.4)
    ))

    static let glass = KeyboardTheme(
        id: "glass",
        name: "Glass",
        light: ThemePalette(
            backdrop: .glass,
            backgroundTop: RGBAColor(hex: 0xDCE3FF, alpha: 0.35),
            backgroundBottom: RGBAColor(hex: 0xEBDDFF, alpha: 0.35),
            key: RGBAColor(hex: 0xFFFFFF, alpha: 0.62),
            specialKey: RGBAColor(hex: 0xFFFFFF, alpha: 0.3),
            text: RGBAColor(hex: 0x1D1838),
            secondaryText: RGBAColor(hex: 0x1D1838, alpha: 0.6),
            accent: RGBAColor(hex: 0x6248E0), accentText: .white,
            border: RGBAColor(hex: 0xFFFFFF, alpha: 0.7), shadow: RGBAColor(hex: 0x2B2160, alpha: 0.12)
        ),
        dark: ThemePalette(
            backdrop: .glass,
            backgroundTop: RGBAColor(hex: 0x1E1B45, alpha: 0.4),
            backgroundBottom: RGBAColor(hex: 0x2B1846, alpha: 0.4),
            key: RGBAColor(hex: 0xFFFFFF, alpha: 0.17),
            specialKey: RGBAColor(hex: 0xFFFFFF, alpha: 0.08),
            text: .white,
            secondaryText: RGBAColor(hex: 0xFFFFFF, alpha: 0.7),
            accent: RGBAColor(hex: 0xA99BFF), accentText: RGBAColor(hex: 0x150F30),
            border: RGBAColor(hex: 0xFFFFFF, alpha: 0.2), shadow: .clear
        ),
        metrics: ThemeMetrics(cornerRadius: 12, keySpacing: 6, fontScale: 1)
    )

    static let ocean = KeyboardTheme(id: "ocean", name: "Ocean", palette: ThemePalette(
        backdrop: .solid,
        backgroundTop: RGBAColor(hex: 0x0C5B78), backgroundBottom: RGBAColor(hex: 0x052F47),
        key: RGBAColor(hex: 0x116079),
        specialKey: RGBAColor(hex: 0x08405A),
        text: RGBAColor(hex: 0xF0FBFF),
        secondaryText: RGBAColor(hex: 0xF0FBFF, alpha: 0.7),
        accent: RGBAColor(hex: 0x4FE0E6), accentText: RGBAColor(hex: 0x03222F),
        border: RGBAColor(hex: 0x8FF1FF, alpha: 0.18), shadow: RGBAColor(hex: 0x001824, alpha: 0.4)
    ), metrics: ThemeMetrics(cornerRadius: 13, keySpacing: 6, fontScale: 1))

    static let purple = KeyboardTheme(id: "purple", name: "Purple", palette: ThemePalette(
        backdrop: .solid,
        backgroundTop: RGBAColor(hex: 0x5B2DB8), backgroundBottom: RGBAColor(hex: 0x331771),
        key: RGBAColor(hex: 0x6E43C9),
        specialKey: RGBAColor(hex: 0x42208B),
        text: .white,
        secondaryText: RGBAColor(hex: 0xFFFFFF, alpha: 0.75),
        accent: RGBAColor(hex: 0xD6BEFF), accentText: RGBAColor(hex: 0x240E54),
        border: RGBAColor(hex: 0xFFFFFF, alpha: 0.12), shadow: RGBAColor(hex: 0x15063A, alpha: 0.4)
    ), metrics: ThemeMetrics(cornerRadius: 11, keySpacing: 6, fontScale: 1))

    static let amoled = KeyboardTheme(id: "amoled", name: "AMOLED", palette: ThemePalette(
        backdrop: .solid,
        backgroundTop: .black, backgroundBottom: .black,
        key: RGBAColor(hex: 0x1B1B20),
        specialKey: RGBAColor(hex: 0x0C0C10),
        text: .white,
        secondaryText: RGBAColor(hex: 0xFFFFFF, alpha: 0.6),
        accent: RGBAColor(hex: 0x9A8CFF), accentText: .black,
        border: RGBAColor(hex: 0xFFFFFF, alpha: 0.13), shadow: .clear
    ))
}
