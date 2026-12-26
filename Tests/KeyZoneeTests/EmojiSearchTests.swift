import XCTest
@testable import KeyZonee

final class EmojiSearchTests: XCTestCase {
    private var index: EmojiSearchIndex!

    override func setUpWithError() throws {
        index = try XCTUnwrap(EmojiSearchIndex())
    }

    func testFindsByName() {
        XCTAssertEqual(index.search("pizza").first, "🍕")
        XCTAssertEqual(index.search("rocket").first, "🚀")
        XCTAssertTrue(index.search("grinning face").contains("😀"))
    }

    func testFindsByAliasAndKeyword() {
        XCTAssertEqual(index.search("thumbsup").first, "👍")
        XCTAssertEqual(index.search("tada").first, "🎉")
        XCTAssertTrue(index.search("lol").contains("😂"))
    }

    func testMatchesUnfinishedWords() {
        XCTAssertTrue(index.search("piz").contains("🍕"))
        XCTAssertTrue(index.search("ele").contains("🐘"))
    }

    func testExactMatchRanksAbovePrefixMatch() {
        let results = index.search("cat")
        XCTAssertLessThan(results.firstIndex(of: "🐈")!, results.firstIndex(of: "🐛") ?? .max)
        XCTAssertEqual(index.search("heart").first, "❤️")
    }

    func testEveryWordMustMatch() {
        let results = index.search("red heart")
        XCTAssertEqual(results.first, "❤️")
        XCTAssertFalse(results.contains("💙"))
    }

    func testIgnoresCaseSpacingAndPunctuation() {
        XCTAssertEqual(index.search("  PIZZA! "), index.search("pizza"))
    }

    func testFindsFlagsAndPlurals() {
        XCTAssertTrue(index.search("flag japan").contains("🇯🇵"))
        XCTAssertTrue(index.search("pakistan").contains("🇵🇰"))
        XCTAssertTrue(index.search("rockets").contains("🚀"))
    }

    func testNoMatchAndEmptyQuery() {
        XCTAssertEqual(index.search("qqqqzz"), [])
        XCTAssertEqual(index.search("   "), [])
    }

    func testHonoursLimitAndSupportFilter() {
        XCTAssertEqual(index.search("face", limit: 5).count, 5)
        XCTAssertFalse(index.search("pizza", isSupported: { $0 != "🍕" }).contains("🍕"))
    }

    func testSuggestionsAreClearIllustrationsOnly() {
        XCTAssertEqual(index.suggestion(for: "pizza"), "🍕")
        XCTAssertEqual(index.suggestion(for: "love"), "❤️")
        for word in ["the", "and", "end", "new", "back", "soon", "with", "it"] {
            XCTAssertNil(index.suggestion(for: word), word)
        }
    }

    func testRejectsDamagedData() {
        XCTAssertNil(EmojiSearchIndex(text: ""))
        XCTAssertNil(EmojiSearchIndex(text: "5\n😀\tsmileys"))
    }
}
