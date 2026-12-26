import Foundation

/// Pure functions that read meaning out of the text around the cursor.
enum TextContext {
    static func isApostrophe(_ character: Character) -> Bool { character == "'" || character == "’" }

    static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || isApostrophe(character)
    }

    /// The word being typed directly before the cursor, or an empty string.
    static func currentWord(in before: String) -> String {
        var word = String(before.reversed().prefix(while: isWordCharacter).reversed())
        // A leading quote is punctuation, not part of the word.
        while let first = word.first, isApostrophe(first) { word.removeFirst() }
        return word
    }

    /// The word before the one being typed, if both are in the same sentence.
    static func previousWord(in before: String) -> String? {
        let head = before.dropLast(currentWord(in: before).count)
        guard let last = head.last, last == " " else { return nil }
        let trimmed = head.trimmingSuffix(while: { $0 == " " })
        let word = currentWord(in: String(trimmed))
        return word.isEmpty ? nil : word
    }

    /// Whether the current word belongs to something that must be left exactly as typed,
    /// such as a hashtag, a handle, a web address or a word containing digits.
    static func isPartOfIdentifier(_ before: String) -> Bool {
        let word = currentWord(in: before)
        guard let previous = before.dropLast(word.count).last else { return false }
        return previous.isNumber || "@#/\\_.:~=&+%$".contains(previous)
    }

    static func isStartOfSentence(_ before: String) -> Bool {
        guard let last = before.last else { return true }
        if last.isNewline { return true }
        guard last.isWhitespace else { return false }
        let trimmed = before.trimmingSuffix(while: { $0.isWhitespace && !$0.isNewline })
        guard var end = trimmed.last else { return true }
        if end.isNewline { return true }
        var rest = trimmed
        while "\"'”’)]".contains(end) {
            rest = rest.dropLast()
            guard let next = rest.last else { return true }
            end = next
        }
        guard ".!?…".contains(end) else { return false }
        // "e.g. " and "i.e. " do not finish a sentence.
        let tail = rest.suffix(4).lowercased()
        return !(tail == "e.g." || tail == "i.e.")
    }

    static func shouldCapitalize(before: String, mode: InputTraits.Capitalization) -> Bool {
        switch mode {
        case .none: return false
        case .allCharacters: return true
        case .words: return before.last.map(\.isWhitespace) ?? true
        case .sentences: return isStartOfSentence(before)
        }
    }

    /// UTF-16 distance to the neighbouring character, so the cursor never stops inside an
    /// emoji sequence. Zero when there is nothing visible in that direction.
    static func cursorStep(before: String, after: String, forward: Bool) -> Int {
        forward ? (after.first?.utf16.count ?? 0) : -(before.last?.utf16.count ?? 0)
    }

    /// How many characters a "delete word" step should remove.
    static func deleteWordLength(in before: String) -> Int {
        let spaces = before.reversed().prefix(while: \.isWhitespace).count
        let word = before.dropLast(spaces).reversed()
            .prefix(while: { !$0.isWhitespace && !EmojiText.isEmoji($0) }).count
        return max(1, spaces + word)
    }
}

extension StringProtocol {
    func trimmingSuffix(while predicate: (Character) -> Bool) -> SubSequence {
        var end = endIndex
        while end > startIndex, predicate(self[index(before: end)]) { end = index(before: end) }
        return self[startIndex..<end]
    }
}
