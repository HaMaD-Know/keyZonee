import XCTest
@testable import KeyZonee

enum TestLanguage {
    static let engine: SuggestionEngine = {
        let lexicon = Lexicon(url: KeyboardResources.locate("lexicon_en", "bin")!)!
        let nextWords = NextWordModel(url: KeyboardResources.locate("nextword_en", "bin")!)!
        let emoji = EmojiSearchIndex()!
        return SuggestionEngine(lexicon: lexicon, nextWords: nextWords, emojiLookup: emoji.suggestion)
    }()

    /// A fresh engine, for tests that teach it to ignore words.
    static func isolated() -> SuggestionEngine {
        SuggestionEngine(lexicon: engine.lexicon, nextWords: nil)
    }
}

final class AutocorrectionTests: XCTestCase {
    private let engine = TestLanguage.engine

    private func correct(_ word: String, sentenceStart: Bool = false) -> String? {
        engine.autocorrector.correction(for: .init(word: word, isSentenceStart: sentenceStart))
    }

    func testFixesCommonMistakes() {
        let expected = [
            "teh": "the", "adn": "and", "recieve": "receive", "definately": "definitely",
            "tommorow": "tomorrow", "beleive": "believe", "seperate": "separate", "becuase": "because",
            "wierd": "weird", "freind": "friend", "helo": "hello", "thier": "their", "wrold": "world",
            "keybpard": "keyboard", "necesary": "necessary", "untill": "until", "whcih": "which",
            "goverment": "government", "peopel": "people", "waht": "what", "jsut": "just"
        ]
        for (typed, correct) in expected {
            XCTAssertEqual(self.correct(typed), correct, typed)
        }
    }

    func testRestoresApostrophesAndCapitals() {
        XCTAssertEqual(correct("dont"), "don't")
        XCTAssertEqual(correct("i"), "I")
        XCTAssertEqual(correct("im"), "I'm")
        XCTAssertEqual(correct("i'm"), "I'm")
        XCTAssertEqual(correct("monday"), "Monday")
        XCTAssertEqual(correct("english"), "English")
        XCTAssertEqual(correct("alot"), "a lot")
        XCTAssertEqual(correct("hamad"), "Hamad")
    }

    func testKeepsTheTypedCapitalisation() {
        XCTAssertEqual(correct("Teh", sentenceStart: true), "The")
        XCTAssertEqual(correct("Dont", sentenceStart: true), "Don't")
        XCTAssertEqual(correct("DONT"), "DON'T")
    }

    func testLeavesCorrectAndIntentionalTextAlone() {
        for word in ["hello", "the", "were", "ill", "well", "its", "NASA", "iPhone", "McDonald", "Zorblax",
                     "naïve", "a", "ok", "Hamad", "ppl", "selfies"] {
            XCTAssertNil(correct(word), word)
        }
    }

    func testIgnoredWordsAndSystemShortcuts() {
        let corrector = TestLanguage.isolated().autocorrector
        XCTAssertEqual(corrector.correction(for: .init(word: "teh", isSentenceStart: false)), "the")
        corrector.ignore("Teh")
        XCTAssertNil(corrector.correction(for: .init(word: "teh", isSentenceStart: false)))
        corrector.setSupplementaryEntries(["omw": "On my way!", "Zorblax": "Zorblax"])
        XCTAssertEqual(corrector.correction(for: .init(word: "omw", isSentenceStart: false)), "On my way!")
        XCTAssertNil(corrector.correction(for: .init(word: "Zorblax", isSentenceStart: true)))
    }

    func testSystemDictionaryCanVetoACorrection() {
        let context = Autocorrector.Context(word: "teh", isSentenceStart: false)
        XCTAssertEqual(engine.correction(for: context, isKnownWord: { _ in false }), "the")
        XCTAssertNil(engine.correction(for: context, isKnownWord: { _ in true }))
    }

    func testCompletions() {
        let words = engine.lexicon.completions(for: "keyb", limit: 3).map(\.word)
        XCTAssertEqual(words.first, "keyboard")
        XCTAssertTrue(engine.lexicon.completions(for: "zzzzq", limit: 3).isEmpty)
        let ranked = engine.lexicon.completions(for: "th", limit: 5)
        XCTAssertEqual(ranked.first?.word, "the")
        XCTAssertEqual(ranked.map(\.frequency), ranked.map(\.frequency).sorted(by: >))
    }

    func testOffensiveWordsAreValidButNeverSuggested() {
        XCTAssertTrue(engine.lexicon.contains("shit"))
        XCTAssertFalse(engine.lexicon.completions(for: "shi", limit: 50).contains { $0.word.hasPrefix("shit") })
        XCTAssertFalse(engine.autocorrector.rankedCorrections(for: "shti", limit: 20).contains { $0.word == "shit" })
    }

    private func suggest(_ text: String, autocorrection: Bool = true, predictions: Bool = true) -> [Suggestion] {
        engine.suggestions(for: SuggestionRequest(before: text, predictions: predictions,
                                                  autocorrection: autocorrection, emoji: true))
    }

    func testSuggestionBarContents() {
        XCTAssertEqual(suggest("teh").prefix(2), [Suggestion(text: "teh", kind: .typed), Suggestion(text: "the", kind: .correction)])
        XCTAssertFalse(suggest("teh", autocorrection: false).contains { $0.kind == .correction || $0.kind == .typed })
        XCTAssertEqual(suggest("teh", predictions: false).count, 2)
        XCTAssertTrue(suggest("I like pizza").contains(Suggestion(text: "🍕", kind: .emoji)))
        XCTAssertTrue(suggest("thank ").contains(Suggestion(text: "you", kind: .nextWord)))
        XCTAssertEqual(suggest("").map(\.text), SuggestionEngine.sentenceStarters)
        XCTAssertEqual(suggest("@some"), [])
        XCTAssertLessThanOrEqual(suggest("th").count, 3)
    }

    func testPreviousWordGuidesCompletion() {
        XCTAssertEqual(suggest("thank y").first?.text, "you")
    }

    func testDamagedFilesAreRejected() {
        XCTAssertNil(Lexicon(data: Data("nonsense".utf8)))
        XCTAssertNil(NextWordModel(data: Data()))
        XCTAssertNil(Lexicon(data: Data("KZL1".utf8) + Data(repeating: 9, count: 8)))
    }

    func testCorrectionIsFastEnoughForTyping() {
        let words = ["definately", "tommorow", "goverment", "recieve", "keybpard", "necesary", "beleive", "seperate"]
        let start = Date()
        for _ in 0..<5 { words.forEach { _ = correct($0) } }
        let perWord = Date().timeIntervalSince(start) / 40
        XCTAssertLessThan(perWord, 0.15, "unoptimised builds are slow, but this should never be noticeable")
    }
}
