import XCTest
@testable import KeyZonee

final class TypingScoreTests: XCTestCase {
    func testPerfectTyping() {
        let score = TypingScore(prompt: "hello world", typed: "hello world", seconds: 12)
        XCTAssertEqual(score.accuracy, 1)
        XCTAssertEqual(score.wordsPerMinute, 11)
    }

    func testMistakesLowerBothNumbers() {
        let score = TypingScore(prompt: "hello world", typed: "hellx world", seconds: 12)
        XCTAssertEqual(score.accuracy, 10.0 / 11, accuracy: 0.001)
        XCTAssertEqual(score.wordsPerMinute, 10)
    }

    func testStoppingEarlyIsNotPunished() {
        XCTAssertEqual(TypingScore(prompt: "hello world", typed: "hello", seconds: 6).accuracy, 1)
    }

    func testEmptyInput() {
        XCTAssertEqual(TypingScore(prompt: "hello", typed: "  ", seconds: 5).wordsPerMinute, 0)
        XCTAssertEqual(TypingScore(prompt: "hello", typed: "hello", seconds: 0).accuracy, 0)
    }

    func testEditDistance() {
        XCTAssertEqual(TypingScore.editDistance(Array("kitten"), Array("sitting")), 3)
        XCTAssertEqual(TypingScore.editDistance([], Array("abc")), 3)
    }
}
