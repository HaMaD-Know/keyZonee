import XCTest
@testable import KeyZonee

@MainActor
final class TypingEngineTests: XCTestCase {
    private func makeEngine(_ text: String = "", after: String = "", traits: InputTraits = InputTraits(),
                            settings: KeyboardSettings = KeyboardSettings()) -> (TypingEngine, MemoryTextTarget) {
        let target = MemoryTextTarget(text, after: after)
        let engine = TypingEngine(target: target, settings: settings, traits: traits)
        engine.suggestionEngine = TestLanguage.isolated()
        engine.refreshCapitalization()
        return (engine, target)
    }

    /// Types text the way the keyboard does, applying shift to letters.
    private func type(_ text: String, on engine: TypingEngine, from start: TimeInterval = 0) {
        var time = start
        for character in text {
            time += 1
            if character == " " {
                engine.typeSpace(at: time)
            } else {
                let string = String(character)
                engine.type(engine.shift.isUppercase ? string.uppercased() : string)
            }
        }
    }

    func testCapitalizesSentencesAutomatically() {
        let (engine, target) = makeEngine()
        type("hello there. how are you", on: engine)
        XCTAssertEqual(target.text, "Hello there. How are you")
    }

    func testCapitalizationCanBeDisabled() {
        var settings = KeyboardSettings()
        settings.autoCapitalization = false
        let (engine, target) = makeEngine(settings: settings)
        type("hello", on: engine)
        XCTAssertEqual(target.text, "hello")
    }

    func testDoubleSpaceMakesAPeriod() {
        let (engine, target) = makeEngine("Hello")
        engine.typeSpace(at: 10)
        engine.typeSpace(at: 10.3)
        XCTAssertEqual(target.text, "Hello. ")
        XCTAssertTrue(engine.shift.isUppercase)
        engine.typeSpace(at: 10.5)
        XCTAssertEqual(target.text, "Hello.  ")
    }

    func testSlowSpacesStaySpaces() {
        let (engine, target) = makeEngine("Hello")
        engine.typeSpace(at: 10)
        engine.typeSpace(at: 12)
        XCTAssertEqual(target.text, "Hello  ")
    }

    func testDoubleSpaceCanBeDisabled() {
        var settings = KeyboardSettings()
        settings.doubleSpacePeriod = false
        let (engine, target) = makeEngine("Hello", settings: settings)
        engine.typeSpace(at: 10)
        engine.typeSpace(at: 10.2)
        XCTAssertEqual(target.text, "Hello  ")
    }

    func testAutocorrectsOnSpaceAndPunctuation() {
        let (engine, target) = makeEngine("I saw ")
        type("teh cat adn", on: engine)
        engine.type(",")
        XCTAssertEqual(target.text, "I saw the cat and,")
    }

    func testBackspaceUndoesACorrectionOnce() {
        let (engine, target) = makeEngine("I saw ")
        type("teh ", on: engine)
        XCTAssertEqual(target.text, "I saw the ")
        engine.backspace()
        XCTAssertEqual(target.text, "I saw teh")
        engine.typeSpace(at: 100)
        XCTAssertEqual(target.text, "I saw teh ", "an undone correction must not be applied again")
        engine.backspace()
        XCTAssertEqual(target.text, "I saw teh")
    }

    func testAutocorrectionCanBeDisabledBySettingsOrField() {
        var settings = KeyboardSettings()
        settings.autocorrection = false
        for (settings, traits) in [
            (settings, InputTraits()),
            (KeyboardSettings(), InputTraits(allowsAutocorrection: false)),
            (KeyboardSettings(), InputTraits(kind: .email)),
            (KeyboardSettings(), InputTraits(isSecure: true))
        ] {
            let (engine, target) = makeEngine("a ", traits: traits, settings: settings)
            type("teh ", on: engine)
            XCTAssertEqual(target.text, "a teh ")
        }
    }

    func testSecureFieldsGetNoSuggestions() {
        let (engine, _) = makeEngine("pass", traits: InputTraits(isSecure: true))
        XCTAssertNil(engine.suggestionRequest(limit: 3))
    }

    func testWordIsNotRewrittenWhenTheCursorIsInsideIt() {
        let (engine, target) = makeEngine("a teh", after: "se")
        XCTAssertNil(engine.suggestionRequest(limit: 3))
        engine.typeSpace(at: 1)
        XCTAssertEqual(target.text, "a teh se")
    }

    func testAcceptingASuggestionManagesSpaces() {
        let (engine, target) = makeEngine("I like piz")
        engine.accept(Suggestion(text: "pizza", kind: .completion))
        XCTAssertEqual(target.text, "I like pizza ")
        engine.type(".")
        XCTAssertEqual(target.text, "I like pizza.")
        engine.typeSpace(at: 5)
        engine.accept(Suggestion(text: "Thanks", kind: .nextWord))
        XCTAssertEqual(target.text, "I like pizza. Thanks ")
        engine.typeSpace(at: 6)
        XCTAssertEqual(target.text, "I like pizza. Thanks ")
    }

    func testChoosingTheTypedWordStopsCorrection() {
        let (engine, target) = makeEngine("a teh")
        engine.accept(Suggestion(text: "teh", kind: .typed))
        XCTAssertEqual(target.text, "a teh ")
        type("teh ", on: engine, from: 50)
        XCTAssertEqual(target.text, "a teh teh ")
    }

    func testHeldBackspaceSpeedsUpToWords() {
        let (engine, target) = makeEngine("one two three")
        engine.backspace(repeatCount: 1)
        XCTAssertEqual(target.text, "one two thre")
        engine.backspace(repeatCount: TypingEngine.wordDeletionThreshold)
        XCTAssertEqual(target.text, "one two ")
        engine.backspace(repeatCount: TypingEngine.wordDeletionThreshold + 1)
        XCTAssertEqual(target.text, "one ")
    }

    func testEmojiInsertionDeletionAndCursorMovement() {
        let (engine, target) = makeEngine("Hi ")
        engine.insertEmoji("👨‍👩‍👧‍👦")
        engine.insertEmoji("🇵🇰")
        XCTAssertTrue(engine.moveCursor(forward: false))
        XCTAssertEqual(target.textAfter, "🇵🇰")
        engine.backspace()
        XCTAssertEqual(target.text, "Hi 🇵🇰")
        XCTAssertTrue(engine.moveCursor(forward: true))
        XCTAssertFalse(engine.moveCursor(forward: true))
        XCTAssertEqual(target.textAfter, "")
    }

    func testShiftAppliesToOneLetterAndCapsLockToAll() {
        let (engine, target) = makeEngine("a ")
        engine.pressShift(at: 0)
        engine.releaseShift()
        type("bc", on: engine)
        engine.toggleCapsLock()
        type("de", on: engine)
        XCTAssertEqual(target.text, "a BcDE")
    }

    func testReturnCapitalizesTheNextLine() {
        let (engine, target) = makeEngine("done")
        engine.typeReturn()
        type("next", on: engine)
        XCTAssertEqual(target.text, "done\nNext")
    }
}
