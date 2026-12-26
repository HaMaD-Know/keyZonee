import Foundation

struct Suggestion: Hashable {
    enum Kind: Hashable {
        /// Exactly what was typed; choosing it declines the pending correction.
        case typed
        /// Applied automatically when the word is finished.
        case correction
        case completion
        case nextWord
        case emoji
    }

    let text: String
    let kind: Kind
}

/// What the suggestion bar needs to know about the text field.
struct SuggestionRequest: Hashable {
    var before: String
    var predictions: Bool
    var autocorrection: Bool
    var emoji: Bool
    var limit = 3
}

/// Produces suggestions from the bundled word list. Safe to call from any thread.
final class SuggestionEngine: @unchecked Sendable {
    static let sentenceStarters = ["I", "The", "Thanks"]

    let lexicon: Lexicon
    let autocorrector: Autocorrector
    private let nextWords: NextWordModel?
    private let emojiLookup: (String) -> String?

    init(lexicon: Lexicon, nextWords: NextWordModel?, emojiLookup: @escaping (String) -> String? = { _ in nil }) {
        self.lexicon = lexicon
        self.nextWords = nextWords
        self.emojiLookup = emojiLookup
        autocorrector = Autocorrector(lexicon: lexicon)
    }

    /// - Parameter isKnownWord: consulted before replacing a word the bundled list lacks.
    func suggestions(for request: SuggestionRequest, isKnownWord: (String) -> Bool = { _ in false }) -> [Suggestion] {
        let word = TextContext.currentWord(in: request.before)
        if word.isEmpty { return nextWordSuggestions(for: request) }
        guard !TextContext.isPartOfIdentifier(request.before) else { return [] }

        let context = correctionContext(before: request.before, word: word)
        var result: [Suggestion] = []
        func add(_ text: String, _ kind: Suggestion.Kind) {
            if result.count < request.limit, !result.contains(where: { $0.text == text }) {
                result.append(Suggestion(text: text, kind: kind))
            }
        }

        if request.autocorrection, let correction = correction(for: context, isKnownWord: isKnownWord) {
            add(word, .typed)
            add(correction, .correction)
        }
        guard request.predictions else { return result }

        for text in completions(of: word, after: TextContext.previousWord(in: request.before), limit: request.limit) {
            add(text, .completion)
        }
        if result.count < request.limit, word.count >= 3, !lexicon.contains(word) {
            for entry in autocorrector.rankedCorrections(for: word) {
                add(autocorrector.match(entry.display, casingOf: word), .completion)
            }
        }
        if request.emoji, word.count >= 2, let emoji = emojiLookup(Lexicon.normalize(word)) {
            if result.count >= request.limit { result.removeLast() }
            result.append(Suggestion(text: emoji, kind: .emoji))
        }
        return result
    }

    func correction(for context: Autocorrector.Context, isKnownWord: (String) -> Bool) -> String? {
        guard let correction = autocorrector.correction(for: context) else { return nil }
        return isCertain(correction, for: context.word) || !isKnownWord(context.word) ? correction : nil
    }

    /// Contractions, shortcuts and pure capitalisation fixes do not need a second opinion from
    /// the system dictionary.
    func isCertain(_ correction: String, for word: String) -> Bool {
        Autocorrector.contractions[Lexicon.normalize(word)] != nil
            || autocorrector.shortcut(for: word) != nil
            || correction.lowercased() == word.lowercased()
    }

    func correctionContext(before: String, word: String) -> Autocorrector.Context {
        Autocorrector.Context(
            word: word,
            isSentenceStart: TextContext.isStartOfSentence(String(before.dropLast(word.count))))
    }

    private func completions(of word: String, after previous: String?, limit: Int) -> [String] {
        let prefix = Lexicon.normalize(word)
        var words: [String] = []
        if let previous, let nextWords, let index = lexicon.nodeIndex(for: previous) {
            words = nextWords.successors(ofNode: index).filter {
                let candidate = $0.lowercased()
                return candidate.hasPrefix(prefix) && candidate != prefix
            }
        }
        for entry in lexicon.completions(for: prefix, limit: limit + words.count) where !words.contains(entry.display) {
            words.append(entry.display)
        }
        return words.prefix(limit).map { autocorrector.match($0, casingOf: word) }
    }

    private func nextWordSuggestions(for request: SuggestionRequest) -> [Suggestion] {
        guard request.predictions else { return [] }
        if TextContext.isStartOfSentence(request.before) {
            return Self.sentenceStarters.prefix(request.limit).map { Suggestion(text: $0, kind: .nextWord) }
        }
        guard let nextWords, let previous = TextContext.previousWord(in: request.before),
              let index = lexicon.nodeIndex(for: previous) else { return [] }
        return nextWords.successors(ofNode: index).prefix(request.limit).map { Suggestion(text: $0, kind: .nextWord) }
    }
}
