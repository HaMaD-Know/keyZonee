import XCTest
@testable import KeyZonee

final class EmojiSequenceTests: XCTestCase {
    private let catalog = EmojiCatalog()

    func testEveryCategoryLoads() {
        for category in EmojiCategory.unicode {
            XCTAssertGreaterThan(catalog.items(in: category).count, 50, category.rawValue)
        }
    }

    func testCatalogMatchesPublishedSequenceCount() throws {
        struct Meta: Decodable { let sequenceCount: Int; let categories: [String: Int] }
        let url = try XCTUnwrap(KeyboardResources.locate("emoji_meta", "json"))
        let meta = try JSONDecoder().decode(Meta.self, from: Data(contentsOf: url))
        var total = 0
        for category in EmojiCategory.unicode {
            let items = catalog.items(in: category)
            XCTAssertEqual(items.count, meta.categories[category.rawValue], category.rawValue)
            total += items.reduce(0) { $0 + 1 + $1.variants.count }
        }
        XCTAssertEqual(total, meta.sequenceCount)
    }

    /// One test per family of sequence that naive code tends to split apart. Emoji newer than
    /// the running OS are skipped because grapheme rules ship with the system.
    func testSequencesAreSingleCharacters() {
        for category in EmojiCategory.unicode {
            for item in EmojiCatalog.parse(KeyboardResources.text("emoji_\(category.rawValue)") ?? "",
                                           isSupported: { $1 <= 15.0 }) {
                for emoji in [item.emoji] + item.variants {
                    XCTAssertEqual(emoji.count, 1, "\(emoji) \(item.name)")
                    XCTAssertTrue(EmojiText.isEmojiOnly(emoji), "\(emoji) \(item.name)")
                }
            }
        }
    }

    func testFamiliesAndJoinedSequencesArePresent() {
        let people = Set(catalog.items(in: .people).map(\.emoji))
        XCTAssertTrue(people.isSuperset(of: ["👨‍👩‍👧‍👦", "👩‍👩‍👦", "👩‍🚀", "🧑‍🤝‍🧑"]))
        XCTAssertTrue(catalog.items(in: .smileys).contains { $0.emoji == "❤️‍🔥" })
        XCTAssertTrue(catalog.items(in: .flags).contains { $0.emoji == "🏴‍☠️" })
        XCTAssertTrue(catalog.items(in: .flags).contains { $0.emoji == "🏴󠁧󠁢󠁳󠁣󠁴󠁿" })
    }

    func testSkinToneVariants() throws {
        let wave = try XCTUnwrap(catalog.item(for: "👋"))
        XCTAssertEqual(wave.variants, ["👋🏻", "👋🏼", "👋🏽", "👋🏾", "👋🏿"])
        XCTAssertEqual(wave.variant(for: .medium), "👋🏽")
        XCTAssertEqual(wave.variant(for: .none), "👋")

        let pizza = try XCTUnwrap(catalog.item(for: "🍕"))
        XCTAssertFalse(pizza.hasVariants)
        XCTAssertEqual(pizza.variant(for: .dark), "🍕")
    }

    func testMixedToneCouplesBelongToTheirBaseEmoji() throws {
        let holdingHands = try XCTUnwrap(catalog.item(for: "👫"))
        XCTAssertEqual(holdingHands.variants.count, 25)
        let handshake = try XCTUnwrap(catalog.item(for: "🤝"))
        XCTAssertEqual(handshake.variants.count, 25)
        XCTAssertTrue(handshake.variants.contains("🫱🏻‍🫲🏿"))
        XCTAssertEqual(holdingHands.variant(for: .dark), "👫🏿")
        XCTAssertEqual(catalog.item(for: "🫱🏻‍🫲🏿")?.emoji, "🤝")
    }

    func testBaseKeyIgnoresToneAndPresentation() {
        XCTAssertEqual(EmojiText.baseKey("🖐🏽"), EmojiText.baseKey("🖐️"))
        XCTAssertNotEqual(EmojiText.baseKey("👩‍🚀"), EmojiText.baseKey("👩‍🚒"))
    }

    func testEmojiDetection() {
        for emoji in ["😀", "❤️", "1️⃣", "🇵🇰", "👨‍👩‍👧‍👦", "✋🏿", "©️"] {
            XCTAssertTrue(EmojiText.isEmojiOnly(emoji), emoji)
        }
        for text in ["a", "1", "#", "", "😀a", "©"] {
            XCTAssertFalse(EmojiText.isEmojiOnly(text), text)
        }
    }

    func testUnsupportedEmojiAreFiltered() {
        let old = EmojiCatalog(isSupported: { $1 < 14 })
        XCTAssertNil(old.item(for: "🫠"))
        XCTAssertNotNil(catalog.item(for: "🫠"))
        // The handshake is older than its toned versions, so only the variants disappear.
        XCTAssertEqual(old.item(for: "🤝")?.variants, [])
    }

    func testPurgeReloadsOnDemand() {
        let before = catalog.items(in: .food)
        catalog.purge()
        XCTAssertEqual(catalog.items(in: .food), before)
    }
}
