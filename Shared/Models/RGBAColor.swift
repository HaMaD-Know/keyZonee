import Foundation

/// A platform-independent, serialisable sRGB colour.
struct RGBAColor: Codable, Hashable {
    var red: Double
    var green: Double
    var blue: Double
    var alpha: Double

    init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = min(max(red, 0), 1)
        self.green = min(max(green, 0), 1)
        self.blue = min(max(blue, 0), 1)
        self.alpha = min(max(alpha, 0), 1)
    }

    /// Creates a colour from a literal such as `0x6C3BD1`.
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    static let white = RGBAColor(hex: 0xFFFFFF)
    static let black = RGBAColor(hex: 0x000000)
    static let clear = RGBAColor(hex: 0x000000, alpha: 0)

    /// The result of drawing this colour over an opaque `background`.
    func composited(over background: RGBAColor) -> RGBAColor {
        RGBAColor(
            red: red * alpha + background.red * (1 - alpha),
            green: green * alpha + background.green * (1 - alpha),
            blue: blue * alpha + background.blue * (1 - alpha)
        )
    }

    func mixed(with other: RGBAColor, amount: Double) -> RGBAColor {
        let t = min(max(amount, 0), 1)
        return RGBAColor(
            red: red + (other.red - red) * t,
            green: green + (other.green - green) * t,
            blue: blue + (other.blue - blue) * t,
            alpha: alpha + (other.alpha - alpha) * t
        )
    }

    func withAlpha(_ value: Double) -> RGBAColor {
        RGBAColor(red: red, green: green, blue: blue, alpha: value)
    }

    /// WCAG relative luminance. Alpha is ignored, so composite first.
    var luminance: Double {
        func linear(_ c: Double) -> Double {
            c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    /// WCAG contrast ratio, from 1 (identical) to 21 (black on white).
    func contrast(with other: RGBAColor) -> Double {
        let a = luminance, b = other.luminance
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    /// Returns this colour if it is readable on `background`, otherwise black or white.
    func readable(on background: RGBAColor, minimumContrast: Double = 4.5) -> RGBAColor {
        if composited(over: background).contrast(with: background) >= minimumContrast { return self }
        return RGBAColor.white.contrast(with: background) >= RGBAColor.black.contrast(with: background)
            ? .white : .black
    }
}
