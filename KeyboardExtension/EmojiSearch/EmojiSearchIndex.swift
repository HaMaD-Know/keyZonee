import Foundation

/// Offline emoji search over names, aliases and keywords.
///
/// The index is prepared by Scripts/build_data.py: a list of emoji, then alphabetically
/// sorted search terms with weighted references into that list. Only slices of the original
/// text are kept, and references are decoded when a term matches.
final class EmojiSearchIndex: @unchecked Sendable {
    private struct Term {
        let token: Substring
        let postings: Substring
    }

    private let emoji: [(text: String, category: EmojiCategory)]
    private let terms: [Term]

    /// Everyday words whose best emoji is not obvious from Unicode names.
    private static let suggestionOverrides: [String: String] = [
        "love": "❤️", "happy": "😊", "sad": "😢", "lol": "😂", "haha": "😂", "hahaha": "🤣", "lmao": "🤣",
        "thanks": "🙏", "congrats": "🎉", "congratulations": "🎉", "party": "🥳", "birthday": "🎂",
        "tired": "😴", "sleepy": "😴", "angry": "😠", "laugh": "😂", "cry": "😢", "crying": "😭",
        "wow": "😮", "omg": "😱", "hello": "👋", "hey": "👋", "bye": "👋", "yes": "👍", "nice": "👌",
        "perfect": "👌", "hot": "🥵", "cold": "🥶", "sun": "☀️", "sunny": "☀️", "rain": "🌧️",
        "coffee": "☕", "beer": "🍺", "food": "🍽️", "money": "💸", "work": "💼", "home": "🏠",
        "gym": "🏋️", "music": "🎵", "travel": "✈️", "christmas": "🎄", "heart": "❤️", "think": "🤔",
        "please": "🙏", "good": "👍", "great": "👍", "awesome": "🤩", "cute": "🥰", "kiss": "😘"
    ]

    init?(text: String) {
        var lines = text.split(separator: "\n")[...]
        guard let header = lines.popFirst(), let count = Int(header), lines.count > count else { return nil }
        emoji = lines.prefix(count).compactMap { line in
            let fields = line.split(separator: "\t")
            guard fields.count == 2, let category = EmojiCategory(rawValue: String(fields[1])) else { return nil }
            return (String(fields[0]), category)
        }
        guard emoji.count == count else { return nil }
        terms = lines.dropFirst(count).compactMap { line in
            guard let tab = line.firstIndex(of: "\t") else { return nil }
            return Term(token: line[..<tab], postings: line[line.index(after: tab)...])
        }
    }

    convenience init?() {
        guard let text = KeyboardResources.text("emoji_search") else { return nil }
        self.init(text: text)
    }

    /// Emoji matching every word of `query`, best match first. The last letters of each word
    /// may still be missing, so "piz" finds 🍕.
    func search(_ query: String, limit: Int = 60, isSupported: (String) -> Bool = { _ in true }) -> [String] {
        let words = Self.tokens(in: query)
        guard !words.isEmpty else { return [] }
        var totals: [Int: Double]?
        for word in words {
            var matches = scores(for: word)
            if matches.isEmpty, word.count > 3, word.hasSuffix("s") { matches = scores(for: String(word.dropLast())) }
            if let current = totals {
                totals = current.reduce(into: [:]) { result, pair in
                    if let extra = matches[pair.key] { result[pair.key] = pair.value + extra }
                }
            } else {
                totals = matches
            }
        }
        let ranked = (totals ?? [:]).sorted { ($1.value, $0.key) < ($0.value, $1.key) }
        var results: [String] = []
        for (index, _) in ranked {
            if results.count == limit { break }
            if isSupported(emoji[index].text) { results.append(emoji[index].text) }
        }
        return results
    }

    /// A single emoji that clearly illustrates `word`, for the suggestion bar.
    func suggestion(for word: String) -> String? {
        if let match = Self.suggestionOverrides[word] { return match }
        guard word.count >= 3 else { return nil }
        let index = lowerBound(word)
        guard index < terms.count, terms[index].token == word,
              let best = decode(terms[index].postings).first, best.weight >= 9 else { return nil }
        let match = emoji[best.index]
        // Symbols such as 🔚 "end" or 🆕 "new" would clutter ordinary sentences.
        return match.category == .symbols || match.category == .flags ? nil : match.text
    }

    static func tokens(in text: String) -> [String] {
        text.lowercased()
            .replacingOccurrences(of: "’", with: "")
            .replacingOccurrences(of: "'", with: "")
            .split { !($0.isLetter || $0.isNumber) }
            .map(String.init)
    }

    private func scores(for word: String) -> [Int: Double] {
        var result: [Int: Double] = [:]
        var index = lowerBound(word)
        while index < terms.count, terms[index].token.utf8.starts(with: word.utf8) {
            let token = terms[index].token
            let quality = token.utf8.count == word.utf8.count
                ? 1 : 0.6 * Double(word.utf8.count) / Double(token.utf8.count)
            for (number, weight) in decode(terms[index].postings) {
                result[number] = max(result[number] ?? 0, Double(weight) * quality)
            }
            index += 1
        }
        return result
    }

    private func lowerBound(_ word: String) -> Int {
        var low = 0, high = terms.count
        while low < high {
            let middle = (low + high) / 2
            if terms[middle].token.utf8.lexicographicallyPrecedes(word.utf8) { low = middle + 1 } else { high = middle }
        }
        return low
    }

    private func decode(_ postings: Substring) -> [(index: Int, weight: Int)] {
        postings.split(separator: " ").compactMap { entry in
            let parts = entry.split(separator: ":")
            guard parts.count == 2, let index = Int(parts[0]), let weight = Int(parts[1]) else { return nil }
            return (index, weight)
        }
    }
}
