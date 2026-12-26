import Foundation

/// Turns key presses into edits: capitalisation, double-space period, autocorrection and its
/// undo, smart spacing after suggestions, and deletion. It has no knowledge of any views.
@MainActor
final class TypingEngine {
    static let doubleSpaceInterval: TimeInterval = 0.8
    /// After this many repeats, holding backspace starts removing whole words.
    static let wordDeletionThreshold = 18

    let target: TextTarget
    var settings: KeyboardSettings
    var traits: InputTraits { didSet { if traits != oldValue { reset() } } }
    private(set) var shift = ShiftController()

    /// Available once the word list has loaded.
    var suggestionEngine: SuggestionEngine?
    /// Asks the system dictionary whether a word missing from the bundled list is valid.
    var isKnownWord: (String) -> Bool = { _ in false }

    private struct AppliedCorrection {
        let original: String
        let replacement: String
        let suffix: String
    }

    private var lastCorrection: AppliedCorrection?
    private var lastSpaceTime: TimeInterval?
    private var hasAutomaticSpace = false

    init(target: TextTarget, settings: KeyboardSettings = KeyboardSettings(), traits: InputTraits = InputTraits()) {
        self.target = target
        self.settings = settings
        self.traits = traits
    }

    var isAutocorrectionActive: Bool {
        settings.autocorrection && traits.allowsAutocorrection && traits.allowsSuggestions
    }

    var arePredictionsActive: Bool { settings.predictions && traits.allowsSuggestions }

    /// What the suggestion bar should show now, or `nil` if it should be empty.
    func suggestionRequest(limit: Int) -> SuggestionRequest? {
        guard isAutocorrectionActive || arePredictionsActive, !target.hasSelection else { return nil }
        // Do not rewrite a word while the cursor is in the middle of it.
        if let next = target.textAfter.first, TextContext.isWordCharacter(next) { return nil }
        return SuggestionRequest(before: target.textBefore, predictions: arePredictionsActive,
                                 autocorrection: isAutocorrectionActive,
                                 emoji: arePredictionsActive && settings.emojiSuggestions, limit: limit)
    }

    // MARK: Shift

    func pressShift(at time: TimeInterval) { shift.press(at: time) }
    func releaseShift() { shift.release() }
    func toggleCapsLock() { shift.toggleCapsLock() }

    /// Re-evaluates automatic capitalisation, for example after the cursor moved.
    func refreshCapitalization() {
        let mode = settings.autoCapitalization || traits.capitalization == .allCharacters
            ? traits.capitalization : .none
        shift.applyAutomatic(TextContext.shouldCapitalize(before: target.textBefore, mode: mode))
    }

    /// Call when the keyboard moves to another field or the host changed the text.
    func reset() {
        lastCorrection = nil
        lastSpaceTime = nil
        hasAutomaticSpace = false
    }

    // MARK: Insertion

    /// Inserts a character key's value. Letters should already have the right case.
    func type(_ text: String) {
        lastSpaceTime = nil
        let isWordPart = text.allSatisfy(TextContext.isWordCharacter)
        let closesWord = !isWordPart && text.count == 1 && ".,!?;:)…".contains(text)
        if closesWord {
            if hasAutomaticSpace, target.textBefore.last == " " { target.deleteBackward() }
            applyCorrection(followedBy: text)
        } else {
            lastCorrection = nil
        }
        hasAutomaticSpace = false
        target.insert(text)
        if text.contains(where: \.isLetter) { shift.didType() }
        refreshCapitalization()
    }

    func typeSpace(at time: TimeInterval) {
        let before = target.textBefore
        if settings.doubleSpacePeriod, traits.allowsSuggestions,
           let last = lastSpaceTime, time - last <= Self.doubleSpaceInterval,
           before.last == " ", let previous = before.dropLast().last,
           previous.isLetter || previous.isNumber || "\"'”’)]%".contains(previous) || EmojiText.isEmoji(previous) {
            target.deleteBackward()
            target.insert(". ")
            lastSpaceTime = nil
            lastCorrection = nil
            hasAutomaticSpace = false
            refreshCapitalization()
            return
        }
        if hasAutomaticSpace, before.last == " " {
            // The space after a chosen suggestion already did this job.
            hasAutomaticSpace = false
            lastSpaceTime = time
            return
        }
        applyCorrection(followedBy: " ")
        target.insert(" ")
        lastSpaceTime = time
        refreshCapitalization()
    }

    func typeReturn() {
        applyCorrection(followedBy: "\n")
        target.insert("\n")
        // The word was submitted, so undoing the correction with backspace would be surprising.
        reset()
        refreshCapitalization()
    }

    func insertEmoji(_ emoji: String) {
        reset()
        target.insert(emoji)
        refreshCapitalization()
    }

    // MARK: Suggestions

    func accept(_ suggestion: Suggestion) {
        let word = TextContext.currentWord(in: target.textBefore)
        switch suggestion.kind {
        case .typed:
            suggestionEngine?.autocorrector.ignore(word)
            target.insert(" ")
        case .nextWord:
            target.insert(suggestion.text + " ")
        case .correction, .completion, .emoji:
            replaceCurrentWord(word, with: suggestion.text + " ")
        }
        reset()
        hasAutomaticSpace = true
        shift.didType()
        refreshCapitalization()
    }

    private func replaceCurrentWord(_ word: String, with replacement: String) {
        for _ in 0..<word.count { target.deleteBackward() }
        target.insert(replacement)
    }

    private func applyCorrection(followedBy suffix: String) {
        lastCorrection = nil
        guard isAutocorrectionActive, let engine = suggestionEngine, !target.hasSelection else { return }
        let before = target.textBefore
        let word = TextContext.currentWord(in: before)
        guard !word.isEmpty, !TextContext.isPartOfIdentifier(before) else { return }
        if let next = target.textAfter.first, TextContext.isWordCharacter(next) { return }
        let context = engine.correctionContext(before: before, word: word)
        guard let correction = engine.correction(for: context, isKnownWord: isKnownWord) else { return }
        replaceCurrentWord(word, with: correction)
        lastCorrection = AppliedCorrection(original: word, replacement: correction, suffix: suffix)
    }

    // MARK: Deletion

    /// - Parameter repeatCount: 0 for the first press, increasing while the key is held.
    func backspace(repeatCount: Int = 0) {
        defer {
            lastSpaceTime = nil
            hasAutomaticSpace = false
            refreshCapitalization()
        }
        if repeatCount == 0, let correction = lastCorrection {
            lastCorrection = nil
            let applied = correction.replacement + correction.suffix
            if target.textBefore.hasSuffix(applied) {
                for _ in 0..<applied.count { target.deleteBackward() }
                target.insert(correction.original)
                suggestionEngine?.autocorrector.ignore(correction.original)
                return
            }
        }
        lastCorrection = nil
        if repeatCount >= Self.wordDeletionThreshold, !target.hasSelection {
            for _ in 0..<TextContext.deleteWordLength(in: target.textBefore) { target.deleteBackward() }
        } else {
            target.deleteBackward()
        }
    }

    // MARK: Cursor

    /// Moves one character left or right, treating an emoji sequence as one character.
    @discardableResult
    func moveCursor(forward: Bool) -> Bool {
        reset()
        let step = TextContext.cursorStep(before: target.textBefore, after: target.textAfter, forward: forward)
        // With no visible context, still ask for one step: the host may simply not report it.
        target.moveCursor(by: step == 0 ? (forward ? 1 : -1) : step)
        return step != 0
    }
}
