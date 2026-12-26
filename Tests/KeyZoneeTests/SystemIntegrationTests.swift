import UIKit
import XCTest
@testable import KeyZonee

/// Checks that depend on iOS itself: fonts, the bundle and the system dictionary.
final class SystemIntegrationTests: XCTestCase {
    func testEmojiFontMeasurements() {
        for emoji in ["😀", "👨‍👩‍👧‍👦", "🇵🇰", "👋🏽", "❤️", "1️⃣", "🧑🏻‍❤️‍💋‍🧑🏿", "🫱🏻‍🫲🏿", "🏴󠁧󠁢󠁳󠁣󠁴󠁿"] {
            XCTAssertTrue(EmojiSupport.isRenderable(emoji), emoji)
        }
        // Two emoji joined in a way no font supports are drawn separately.
        XCTAssertFalse(EmojiSupport.isRenderable("🍕\u{200D}🚀"))
        XCTAssertFalse(EmojiSupport.isRenderable("A"))
        // An unassigned code point.
        XCTAssertFalse(EmojiSupport.isRenderable("\u{1FAFF}"))
    }

    /// The support check skips measuring emoji up to version 15.0, so verify that assumption.
    func testBaselineEmojiAreAllDrawable() {
        var missing: [String] = []
        for category in EmojiCategory.unicode {
            let items = EmojiCatalog.parse(KeyboardResources.text("emoji_\(category.rawValue)") ?? "",
                                           isSupported: { $1 <= EmojiSupport.baselineVersion })
            missing += items.flatMap { [$0.emoji] + $0.variants }.filter { !EmojiSupport.isRenderable($0) }
        }
        XCTAssertEqual(missing, [])
    }

    func testCatalogOnThisSystem() {
        let supported = EmojiCatalog(isSupported: EmojiSupport.isSupported)
        let everything = EmojiCatalog()
        let count = { (catalog: EmojiCatalog) in EmojiCategory.unicode.reduce(0) { $0 + catalog.items(in: $1).count } }
        print("KeyZonee: iOS \(UIDevice.current.systemVersion) can draw \(count(supported)) of \(count(everything)) emoji")
        XCTAssertGreaterThan(count(supported), 1800)
    }

    @MainActor
    func testSystemDictionary() {
        XCTAssertTrue(KeyboardServices.shared.isKnownWord("keyboard"))
        XCTAssertFalse(KeyboardServices.shared.isKnownWord("keybpardz"))
    }

    func testExtensionIsEmbeddedAndConfigured() throws {
        let plugIns = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let bundle = try XCTUnwrap(FileManager.default.contentsOfDirectory(at: plugIns, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "appex" }.compactMap(Bundle.init(url:)).first)
        XCTAssertEqual(bundle.bundleIdentifier, "com.keyzonee.app.keyboard")
        XCTAssertEqual(KeyboardActivation.extensionIdentifier, bundle.bundleIdentifier)
        let configuration = try XCTUnwrap(bundle.infoDictionary?["NSExtension"] as? [String: Any])
        XCTAssertEqual(configuration["NSExtensionPointIdentifier"] as? String, "com.apple.keyboard-service")
        for resource in ["lexicon_en.bin", "nextword_en.bin", "emoji_search.tsv", "emoji_people.tsv"] {
            XCTAssertNotNil(bundle.url(forResource: resource, withExtension: nil), resource)
        }
    }

    func testActivationStatus() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "activation-test"))
        defer { defaults.removePersistentDomain(forName: "activation-test") }
        defaults.set(["en_US@sw=QWERTY;hw=Automatic"], forKey: "AppleKeyboards")
        XCTAssertEqual(KeyboardActivation.current(defaults: defaults, extensionIdentifier: "com.keyzonee.app.keyboard"), .disabled)
        defaults.set(["en_US@sw=QWERTY;hw=Automatic", "com.keyzonee.app.keyboard"], forKey: "AppleKeyboards")
        XCTAssertEqual(KeyboardActivation.current(defaults: defaults, extensionIdentifier: "com.keyzonee.app.keyboard"), .enabled)
        XCTAssertEqual(KeyboardActivation.current(defaults: defaults, extensionIdentifier: nil), .unknown)
    }

    func testDocumentsAreBundled() {
        for (name, fileExtension) in [("LICENSE", ""), ("PRIVACY", "md"), ("THIRD_PARTY_NOTICES", "md")] {
            XCTAssertNotNil(Bundle.main.url(forResource: name, withExtension: fileExtension), name)
        }
    }
}
