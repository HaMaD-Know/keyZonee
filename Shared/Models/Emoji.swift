import Foundation

enum SkinTone: String, Codable, CaseIterable, Identifiable {
    case none, light, mediumLight, medium, mediumDark, dark

    var id: String { rawValue }

    var modifier: Unicode.Scalar? {
        switch self {
        case .none: return nil
        case .light: return "\u{1F3FB}"
        case .mediumLight: return "\u{1F3FC}"
        case .medium: return "\u{1F3FD}"
        case .mediumDark: return "\u{1F3FE}"
        case .dark: return "\u{1F3FF}"
        }
    }

    var name: String {
        switch self {
        case .none: return "Default"
        case .light: return "Light"
        case .mediumLight: return "Medium-light"
        case .medium: return "Medium"
        case .mediumDark: return "Medium-dark"
        case .dark: return "Dark"
        }
    }

    /// A raised hand in this tone, for pickers.
    var sample: String {
        guard let modifier else { return "✋" }
        return "✋" + String(Character(modifier))
    }
}

enum EmojiCategory: String, Codable, CaseIterable, Identifiable {
    case recents, favourites
    case smileys, people, animals, food, travel, activities, objects, symbols, flags

    var id: String { rawValue }

    /// Categories backed by a Unicode data file, in display order.
    static let unicode: [EmojiCategory] = allCases.filter { $0 != .recents && $0 != .favourites }

    var title: String {
        switch self {
        case .recents: return "Recents"
        case .favourites: return "Favourites"
        case .smileys: return "Smileys & Emotion"
        case .people: return "People & Body"
        case .animals: return "Animals & Nature"
        case .food: return "Food & Drink"
        case .travel: return "Travel & Places"
        case .activities: return "Activities"
        case .objects: return "Objects"
        case .symbols: return "Symbols"
        case .flags: return "Flags"
        }
    }

    var symbolName: String {
        switch self {
        case .recents: return "clock"
        case .favourites: return "star"
        case .smileys: return "face.smiling"
        case .people: return "person.2"
        case .animals: return "pawprint"
        case .food: return "fork.knife"
        case .travel: return "car"
        case .activities: return "soccerball"
        case .objects: return "lightbulb"
        case .symbols: return "heart"
        case .flags: return "flag"
        }
    }
}

/// One emoji as listed by Unicode, with every skin-tone sequence that is recommended
/// for general interchange. Sequences are stored verbatim and never assembled by hand.
struct EmojiItem: Hashable, Identifiable {
    let emoji: String
    let name: String
    let variants: [String]

    var id: String { emoji }
    var hasVariants: Bool { !variants.isEmpty }

    /// The variant where every person has the given tone, or the plain emoji.
    func variant(for tone: SkinTone) -> String {
        guard let wanted = tone.modifier else { return emoji }
        return variants.first { variant in
            let tones = variant.unicodeScalars.filter(EmojiText.isSkinTone)
            return !tones.isEmpty && tones.allSatisfy { $0 == wanted }
        } ?? emoji
    }
}

/// Helpers for text that may contain multi-scalar emoji sequences.
enum EmojiText {
    static func isSkinTone(_ scalar: Unicode.Scalar) -> Bool {
        (0x1F3FB...0x1F3FF).contains(scalar.value)
    }

    /// The emoji without skin tones or variation selectors, for grouping variants together.
    static func baseKey(_ emoji: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in emoji.unicodeScalars where !isSkinTone(scalar) && scalar.value != 0xFE0F {
            scalars.append(scalar)
        }
        return String(scalars)
    }

    static func isEmoji(_ character: Character) -> Bool {
        guard let first = character.unicodeScalars.first else { return false }
        if first.properties.isEmojiPresentation { return true }
        // Digits, #, * and symbols such as © count only when followed by a selector or combiner.
        return first.properties.isEmoji && character.unicodeScalars.contains {
            $0.value == 0xFE0F || $0.value == 0x20E3 || $0.value == 0x200D || isSkinTone($0)
        }
    }

    /// True for one or more emoji and nothing else.
    static func isEmojiOnly(_ text: String) -> Bool {
        !text.isEmpty && text.allSatisfy(isEmoji)
    }
}
