import XCTest
@testable import KeyZonee

final class TextContextTests: XCTestCase {
    func testCurrentAndPreviousWord() {
        XCTAssertEqual(TextContext.currentWord(in: "Hello wor"), "wor")
        XCTAssertEqual(TextContext.currentWord(in: "I don't"), "don't")
        XCTAssertEqual(TextContext.currentWord(in: "say 'hel"), "hel")
        XCTAssertEqual(TextContext.currentWord(in: "Hello "), "")
        XCTAssertEqual(TextContext.previousWord(in: "thank yo"), "thank")
        XCTAssertEqual(TextContext.previousWord(in: "thank "), "thank")
        XCTAssertNil(TextContext.previousWord(in: "Done. yo"))
        XCTAssertNil(TextContext.previousWord(in: "yo"))
    }

    func testSentenceStarts() {
        for text in ["", "Hi. ", "Really? ", "Wow!\n", "line\n", "He said \"no.\" ", "Wait… "] {
            XCTAssertTrue(TextContext.isStartOfSentence(text), text)
        }
        for text in ["Hi.", "Hi ", "a, ", "3.", "e.g. ", "i.e. "] {
            XCTAssertFalse(TextContext.isStartOfSentence(text), text)
        }
    }

    func testCapitalizationModes() {
        XCTAssertFalse(TextContext.shouldCapitalize(before: "", mode: .none))
        XCTAssertTrue(TextContext.shouldCapitalize(before: "abc", mode: .allCharacters))
        XCTAssertTrue(TextContext.shouldCapitalize(before: "john ", mode: .words))
        XCTAssertFalse(TextContext.shouldCapitalize(before: "john ", mode: .sentences))
    }

    func testIdentifiersAreRecognised() {
        for text in ["@hamad", "#keybord", "www.exampl", "v2beta", "a/pth", "user_nme"] {
            XCTAssertTrue(TextContext.isPartOfIdentifier(text), text)
        }
        XCTAssertFalse(TextContext.isPartOfIdentifier("plain wrd"))
    }

    func testCursorStepsOverWholeEmoji() {
        let family = "👨‍👩‍👧‍👦"
        XCTAssertEqual(TextContext.cursorStep(before: "a" + family, after: "", forward: false), -family.utf16.count)
        XCTAssertEqual(TextContext.cursorStep(before: "", after: "🇵🇰b", forward: true), 4)
        XCTAssertEqual(TextContext.cursorStep(before: "ab", after: "", forward: true), 0)
    }

    func testDeleteWordLength() {
        XCTAssertEqual(TextContext.deleteWordLength(in: "hello world"), 5)
        XCTAssertEqual(TextContext.deleteWordLength(in: "hello world  "), 7)
        XCTAssertEqual(TextContext.deleteWordLength(in: "hi 😀"), 1)
        XCTAssertEqual(TextContext.deleteWordLength(in: ""), 1)
    }
}
