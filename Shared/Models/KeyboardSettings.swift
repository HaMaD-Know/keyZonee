import Foundation

/// Everything the user can configure about typing. All values have safe defaults, and
/// decoding tolerates missing or unknown fields so older data survives app updates.
struct KeyboardSettings: Codable, Hashable {
    enum KeySize: String, Codable, CaseIterable, Identifiable {
        case small, standard, large
        var id: String { rawValue }
        /// Change to the gap between keys, in points. Touch areas always fill the gap.
        var spacingAdjustment: Double {
            switch self {
            case .small: return 2.5
            case .standard: return 0
            case .large: return -2
            }
        }
    }

    enum HapticStrength: String, Codable, CaseIterable, Identifiable {
        case light, medium, strong
        var id: String { rawValue }
    }

    static let heightScaleRange = 0.85...1.25
    static let longPressDelayRange = 0.2...0.8

    var autocorrection = true
    var predictions = true
    var autoCapitalization = true
    var doubleSpacePeriod = true
    var sounds = true
    var haptics = false
    var hapticStrength = HapticStrength.light

    var keyPopups = true
    var longPressAlternates = true
    var longPressDelay = 0.35
    var spaceCursor = true

    var keySize = KeySize.standard
    var heightScale = 1.0

    var emojiSuggestions = true
    var recordRecentEmoji = true
    var preferredSkinTone = SkinTone.none

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = KeyboardSettings()
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            ((try? c.decodeIfPresent(T.self, forKey: key)) ?? nil) ?? fallback
        }
        autocorrection = value(.autocorrection, d.autocorrection)
        predictions = value(.predictions, d.predictions)
        autoCapitalization = value(.autoCapitalization, d.autoCapitalization)
        doubleSpacePeriod = value(.doubleSpacePeriod, d.doubleSpacePeriod)
        sounds = value(.sounds, d.sounds)
        haptics = value(.haptics, d.haptics)
        hapticStrength = value(.hapticStrength, d.hapticStrength)
        keyPopups = value(.keyPopups, d.keyPopups)
        longPressAlternates = value(.longPressAlternates, d.longPressAlternates)
        longPressDelay = value(.longPressDelay, d.longPressDelay).clamped(to: Self.longPressDelayRange)
        spaceCursor = value(.spaceCursor, d.spaceCursor)
        keySize = value(.keySize, d.keySize)
        heightScale = value(.heightScale, d.heightScale).clamped(to: Self.heightScaleRange)
        emojiSuggestions = value(.emojiSuggestions, d.emojiSuggestions)
        recordRecentEmoji = value(.recordRecentEmoji, d.recordRecentEmoji)
        preferredSkinTone = value(.preferredSkinTone, d.preferredSkinTone)
    }
}
