import Foundation

/// Decides what a finished word should be replaced with. Works entirely offline.
final class Autocorrector: @unchecked Sendable {
    struct Context: Hashable {
        var word: String
        /// True when the word starts a sentence, where a capital letter carries no meaning.
        var isSentenceStart: Bool
    }

    /// Common contractions typed without the apostrophe. Forms that are words themselves
    /// ("were", "ill", "well", "shell", "hell", "its", "id") are deliberately absent.
    static let contractions: [String: String] = [
        "i": "I", "im": "I'm", "ive": "I've", "dont": "don't", "cant": "can't", "wont": "won't",
        "didnt": "didn't", "doesnt": "doesn't", "isnt": "isn't", "arent": "aren't", "wasnt": "wasn't",
        "werent": "weren't", "hasnt": "hasn't", "havent": "haven't", "hadnt": "hadn't",
        "couldnt": "couldn't", "wouldnt": "wouldn't", "shouldnt": "shouldn't", "thats": "that's",
        "whats": "what's", "theres": "there's", "youre": "you're", "youve": "you've", "youll": "you'll",
        "theyre": "they're", "theyve": "they've", "theyll": "they'll", "weve": "we've", "hes": "he's",
        "shes": "she's", "couldve": "could've", "shouldve": "should've", "wouldve": "would've",
        "oclock": "o'clock", "yall": "y'all",
        "alot": "a lot", "aswell": "as well", "infact": "in fact"
    ]

    private let lexicon: Lexicon
    private let lock = NSLock()
    private var ignored: Set<String> = []
    private var shortcuts: [String: String] = [:]

    init(lexicon: Lexicon) {
        self.lexicon = lexicon
    }

    /// Stops correcting a word after the user undid its correction. Kept in memory only.
    func ignore(_ word: String) {
        lock.withLock { _ = ignored.insert(Lexicon.normalize(word)) }
    }

    /// Text replacements and names supplied by iOS (`UILexicon`), keyed by what is typed.
    func setSupplementaryEntries(_ entries: [String: String]) {
        let normalized = entries.map { (Lexicon.normalize($0.key), $0.value) }
        lock.withLock { shortcuts = Dictionary(normalized, uniquingKeysWith: { first, _ in first }) }
    }

    func shortcut(for word: String) -> String? {
        lock.withLock { shortcuts[Lexicon.normalize(word)] }
    }

    /// The text that should replace `context.word`, or `nil` to leave it alone.
    func correction(for context: Context) -> String? {
        let typed = context.word
        let normalized = Lexicon.normalize(typed)
        let (isIgnored, shortcut) = lock.withLock { (ignored.contains(normalized), shortcuts[normalized]) }
        guard !isIgnored else { return nil }
        if let shortcut { return shortcut == typed ? nil : shortcut }

        if let contraction = Self.contractions[normalized] {
            return differing(match(contraction, casingOf: typed), from: typed)
        }
        if let entry = lexicon.entry(for: normalized) {
            // The word is fine; at most restore the capital in "monday" or "i'm".
            return entry.isCapitalized && typed == typed.lowercased()
                ? differing(entry.display, from: typed) : nil
        }

        guard typed.count >= 2, isPlainEnglish(normalized), !looksIntentional(context) else { return nil }
        guard let best = rankedCorrections(for: normalized).first else { return nil }
        return differing(match(best.display, casingOf: typed), from: typed)
    }

    /// Plausible corrections, best first, without deciding whether to apply them.
    func rankedCorrections(for word: String, limit: Int = 3) -> [Lexicon.Entry] {
        let normalized = Lexicon.normalize(word)
        guard normalized.count >= 2, isPlainEnglish(normalized) else { return [] }
        let length = normalized.count
        let maximumCost: Double
        switch length {
        case 2: maximumCost = 0.6
        case 3: maximumCost = 0.95
        case 4: maximumCost = 1.25
        case 5...7: maximumCost = 1.7
        default: maximumCost = 2.3
        }
        // Short words have many neighbours, so only very common ones are credible.
        let minimumFrequency = length <= 3 ? 130 : length == 4 ? 90 : 40
        return lexicon.corrections(for: normalized, maximumCost: maximumCost, limit: 60)
            .filter { $0.entry.frequency >= minimumFrequency }
            .sorted { score($0, typed: normalized) > score($1, typed: normalized) }
            .prefix(limit)
            .map(\.entry)
    }

    private func score(_ candidate: Lexicon.Correction, typed: String) -> Double {
        // One full edit is worth about 90 steps of the 255-step log frequency scale.
        Double(candidate.entry.frequency) - candidate.cost * 90
    }

    private func differing(_ result: String, from typed: String) -> String? {
        result == typed ? nil : result
    }

    private func isPlainEnglish(_ normalized: String) -> Bool {
        normalized.utf8.allSatisfy { (0x61...0x7A).contains($0) || $0 == 0x27 }
    }

    /// Acronyms, camel case and deliberately capitalised names are left alone.
    private func looksIntentional(_ context: Context) -> Bool {
        let word = context.word
        let capitals = word.filter(\.isUppercase).count
        if capitals == 0 { return false }
        if capitals == 1, word.first?.isUppercase == true { return !context.isSentenceStart }
        return true
    }

    /// Gives `replacement` the capitalisation pattern of what the user typed.
    func match(_ replacement: String, casingOf typed: String) -> String {
        let letters = typed.filter(\.isLetter)
        if letters.count > 1, letters.allSatisfy(\.isUppercase) { return replacement.uppercased() }
        if typed.first?.isUppercase == true { return replacement.capitalizingFirstLetter() }
        return replacement
    }
}
