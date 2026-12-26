import Foundation

/// The host text field's requirements, copied out of `UITextInputTraits`.
struct InputTraits: Hashable {
    enum Kind: Hashable {
        case text, email, url, webSearch, social, numberPad, decimalPad, numbersAndPunctuation
    }

    enum ReturnKey: Hashable {
        case newline, go, join, next, route, search, send, done, emergencyCall, continueKey

        var label: String {
            switch self {
            case .newline: return "return"
            case .go: return "go"
            case .join: return "join"
            case .next: return "next"
            case .route: return "route"
            case .search: return "search"
            case .send: return "send"
            case .done: return "done"
            case .emergencyCall: return "SOS"
            case .continueKey: return "continue"
            }
        }

        /// Keys that perform an action are drawn in the accent colour.
        var isAction: Bool { self != .newline }
    }

    enum Capitalization: Hashable { case none, words, sentences, allCharacters }

    var kind: Kind = .text
    var returnKey: ReturnKey = .newline
    var capitalization: Capitalization = .sentences
    var allowsAutocorrection = true
    var isSecure = false
    var isDark = false
    var returnKeyNeedsText = false

    /// Fields that hold addresses, codes or secrets never get suggestions or corrections.
    var allowsSuggestions: Bool {
        guard !isSecure else { return false }
        switch kind {
        case .text, .webSearch, .social: return true
        case .email, .url, .numberPad, .decimalPad, .numbersAndPunctuation: return false
        }
    }
}
