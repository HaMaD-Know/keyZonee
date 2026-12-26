import UIKit

/// Everything a key needs to draw itself apart from the key definition.
struct KeyAppearance: Equatable {
    var theme: ResolvedTheme
    var formFactor: FormFactor
    var shift: ShiftController.State
    var returnKey: InputTraits.ReturnKey
    var isReturnEnabled: Bool

    var isUppercase: Bool { shift != .off }

    func letterFont(size: CGFloat? = nil) -> UIFont {
        Self.rounded((size ?? formFactor.letterFontSize) * theme.metrics.fontScale, weight: .regular)
    }

    var controlFont: UIFont {
        Self.rounded(formFactor.controlFontSize * min(theme.metrics.fontScale, 1.15), weight: .medium)
    }

    static func rounded(_ size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let weight = UIAccessibility.isBoldTextEnabled ? UIFont.Weight.bold : weight
        let font = UIFont.systemFont(ofSize: size, weight: weight)
        return font.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: size) } ?? font
    }
}

/// What a key shows: text or an SF Symbol, plus how it is described to VoiceOver.
struct KeyFace: Equatable {
    var title: String?
    var symbol: String?
    var secondary: String?
    var accessibilityLabel: String
    var usesControlFont = false

    init(key: KeyDefinition, appearance: KeyAppearance) {
        switch key.action {
        case .text(let text):
            title = key.output(uppercase: appearance.isUppercase && key.isLetter)
            secondary = key.secondary
            if appearance.isUppercase, let shifted = key.secondary, !key.isLetter {
                title = shifted
                secondary = text
            }
            accessibilityLabel = Self.spokenNames[title ?? text] ?? title ?? text
            usesControlFont = text.count > 1
        case .shift:
            symbol = switch appearance.shift {
            case .off: "shift"
            case .on: "shift.fill"
            case .capsLock: "capslock.fill"
            }
            accessibilityLabel = "Shift"
        case .capsLock:
            symbol = appearance.shift == .capsLock ? "capslock.fill" : "capslock"
            accessibilityLabel = "Caps lock"
        case .backspace:
            symbol = "delete.left"
            accessibilityLabel = "Delete"
        case .space:
            title = "KeyZonee"
            accessibilityLabel = "Space"
            usesControlFont = true
        case .returnKey:
            title = appearance.returnKey.label
            accessibilityLabel = appearance.returnKey.label.capitalizingFirstLetter()
            usesControlFont = true
        case .page(let page):
            usesControlFont = true
            switch page {
            case .letters:
                title = "ABC"
                accessibilityLabel = "Letters"
            case .numbers, .numberPad:
                title = appearance.formFactor.isPad ? ".?123" : "123"
                accessibilityLabel = "Numbers"
            case .symbols:
                title = "#+="
                accessibilityLabel = "Symbols"
            }
        case .emoji:
            symbol = "face.smiling"
            accessibilityLabel = "Emoji"
        case .nextKeyboard:
            symbol = "globe"
            accessibilityLabel = "Next keyboard"
        case .cursorLeft:
            symbol = "arrow.left"
            accessibilityLabel = "Move cursor left"
        case .cursorRight:
            symbol = "arrow.right"
            accessibilityLabel = "Move cursor right"
        case .tab:
            symbol = "arrow.right.to.line"
            accessibilityLabel = "Tab"
        case .dismiss:
            symbol = "keyboard.chevron.compact.down"
            accessibilityLabel = "Hide keyboard"
        }
    }

    private static let spokenNames = [
        ".": "Period", ",": "Comma", "?": "Question mark", "!": "Exclamation mark", "'": "Apostrophe",
        "\"": "Quotation mark", "-": "Hyphen", "/": "Slash", ":": "Colon", ";": "Semicolon",
        "(": "Left parenthesis", ")": "Right parenthesis", "[": "Left bracket", "]": "Right bracket",
        "{": "Left brace", "}": "Right brace", "\\": "Backslash", "|": "Vertical bar", "~": "Tilde",
        "_": "Underscore", "`": "Backtick", "^": "Caret", "•": "Bullet", "…": "Ellipsis", "–": "En dash"
    ]
}
