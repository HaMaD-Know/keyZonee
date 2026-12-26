import XCTest
@testable import KeyZonee

final class EmojiCollectionsTests: XCTestCase {
    func testRecentsAreNewestFirstWithoutDuplicates() {
        var recents = RecentEmoji()
        ["😀", "🍕", "🚀", "😀"].forEach { recents.record($0) }
        XCTAssertEqual(recents.items, ["😀", "🚀", "🍕"])
    }

    func testRecentsDropTheOldestBeyondTheLimit() {
        var recents = RecentEmoji()
        let emoji = (0..<(RecentEmoji.limit + 5)).map { String(UnicodeScalar(0x1F400 + $0)!) }
        emoji.forEach { recents.record($0) }
        XCTAssertEqual(recents.items.count, RecentEmoji.limit)
        XCTAssertEqual(recents.items.first, emoji.last)
        XCTAssertFalse(recents.items.contains(emoji[0]))
    }

    func testRecentsInitializerKeepsOrder() {
        XCTAssertEqual(RecentEmoji(["😀", "🍕"]).items, ["😀", "🍕"])
    }

    func testRemovingAndClearingRecents() {
        var recents = RecentEmoji(["😀", "🍕", "🚀"])
        recents.remove("🍕")
        XCTAssertEqual(recents.items, ["😀", "🚀"])
        recents.clear()
        XCTAssertEqual(recents.items, [])
    }

    func testFavouritesRejectDuplicatesTextAndLongCombinations() {
        var favourites = FavouriteEmoji()
        XCTAssertTrue(favourites.add("👨‍👩‍👧‍👦"))
        XCTAssertFalse(favourites.add("👨‍👩‍👧‍👦"))
        XCTAssertFalse(favourites.add("hello"))
        XCTAssertFalse(favourites.add("😀😀😀😀😀😀😀"))
        XCTAssertTrue(favourites.add("🎉🥳🎂"))
        XCTAssertEqual(favourites.items, ["👨‍👩‍👧‍👦", "🎉🥳🎂"])
    }

    func testFavouritesToggleMoveAndRemove() {
        var favourites = FavouriteEmoji(["😀", "🍕", "🚀", "🎉"])
        favourites.toggle("🍕")
        XCTAssertEqual(favourites.items, ["😀", "🚀", "🎉"])
        favourites.move(from: IndexSet(integer: 2), to: 0)
        XCTAssertEqual(favourites.items, ["🎉", "😀", "🚀"])
        favourites.move(from: IndexSet(integer: 0), to: 3)
        XCTAssertEqual(favourites.items, ["😀", "🚀", "🎉"])
        favourites.remove(at: IndexSet([0, 2]))
        XCTAssertEqual(favourites.items, ["🚀"])
    }

    func testVariantChoicesAreSharedAcrossTonesOfOneEmoji() {
        var choices = EmojiVariantChoices()
        choices.setChoice("👋🏽", for: "👋")
        XCTAssertEqual(choices.choice(for: "👋"), "👋🏽")
        XCTAssertEqual(choices.choice(for: "👋🏿"), "👋🏽")
        XCTAssertNil(choices.choice(for: "👍"))
    }
}
