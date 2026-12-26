import Foundation

enum KeyboardPage: Hashable {
    case letters, numbers, symbols, numberPad
}

enum KeyAction: Hashable {
    case text(String)
    case shift
    case capsLock
    case backspace
    case space
    case returnKey
    case page(KeyboardPage)
    case emoji
    case nextKeyboard
    case cursorLeft
    case cursorRight
    case tab
    case dismiss
}

struct KeyDefinition: Hashable, Identifiable {
    enum Width: Hashable {
        /// A multiple of the layout's column width.
        case columns(Double)
        /// Shares whatever the row has left.
        case flexible
    }

    let id: String
    let action: KeyAction
    var width: Width = .columns(1)
    /// Second character: typed by flicking down, or with shift for keys that are not letters.
    var secondary: String?
    /// Characters offered on a long press.
    var alternates: [String] = []

    init(_ id: String, _ action: KeyAction, width: Width = .columns(1), secondary: String? = nil) {
        self.id = id
        self.action = action
        self.width = width
        self.secondary = secondary
        if case .text(let text) = action { alternates = KeyAlternates.table[text] ?? [] }
    }

    static func text(_ text: String, secondary: String? = nil, width: Width = .columns(1)) -> KeyDefinition {
        KeyDefinition("char-\(text)", .text(text), width: width, secondary: secondary)
    }

    var isLetter: Bool {
        if case .text(let text) = action { return text.count == 1 && text.first!.isLetter }
        return false
    }

    /// Letter and punctuation keys, as opposed to controls.
    var isCharacter: Bool {
        if case .text = action { return true }
        return false
    }

    /// The text this key inserts, or `nil` for control keys.
    func output(uppercase: Bool) -> String? {
        guard case .text(let text) = action else { return nil }
        guard uppercase else { return text }
        return isLetter ? text.uppercased() : secondary ?? text
    }

    func alternates(uppercase: Bool) -> [String] {
        guard uppercase, isLetter else { return alternates }
        // "ß".uppercased() is "SS", which is not what a single key press should produce.
        return alternates.map { $0 == "ß" ? "ẞ" : $0.uppercased() }
    }
}

struct KeyboardLayout: Hashable {
    var rows: [[KeyDefinition]]
    /// How many standard keys fit across; sets the width of `.columns(1)`.
    var columns: Double

    var keys: [KeyDefinition] { rows.flatMap { $0 } }
}

/// Characters offered on a long press, closest to the finger first.
enum KeyAlternates {
    static let table: [String: [String]] = [
        "a": ["à", "á", "â", "ä", "æ", "ã", "å", "ā"],
        "c": ["ç", "ć", "č"],
        "d": ["ð", "ď"],
        "e": ["é", "è", "ê", "ë", "ē", "ė", "ę"],
        "g": ["ğ", "ġ"],
        "h": ["ħ"],
        "i": ["í", "ì", "î", "ï", "ī", "į", "ı"],
        "k": ["ķ"],
        "l": ["ł", "ļ", "ľ"],
        "n": ["ñ", "ń", "ň", "ņ"],
        "o": ["ó", "ò", "ô", "ö", "õ", "ø", "œ", "ō"],
        "r": ["ř", "ŕ"],
        "s": ["ß", "ś", "š", "ş"],
        "t": ["þ", "ť", "ț"],
        "u": ["ú", "ù", "û", "ü", "ū", "ů"],
        "w": ["ŵ"],
        "y": ["ý", "ÿ", "ŷ"],
        "z": ["ž", "ź", "ż"],
        "0": ["°", "∅"],
        "1": ["¹", "½", "¼", "⅓"],
        "2": ["²", "⅔"],
        "3": ["³", "¾"],
        "-": ["–", "—", "•", "·"],
        "/": ["\\"],
        "$": ["€", "£", "¥", "₹", "₩", "₽", "¢"],
        "&": ["§"],
        "\"": ["“", "”", "„", "«", "»"],
        "'": ["’", "‘", "`"],
        ".": ["…", ".com", ".net", ".org"],
        "?": ["¿"],
        "!": ["¡"],
        "%": ["‰"],
        "=": ["≠", "≈", "±"],
        "+": ["±"],
        "*": ["×", "†"],
        "#": ["№"],
        "€": ["£", "¥", "₹", "₽"],
        "£": ["€", "¥", "₹", "₽"],
        "<": ["≤", "«", "←"],
        ">": ["≥", "»", "→"],
        ".com": [".net", ".org", ".edu", ".io", ".co.uk"]
    ]
}
