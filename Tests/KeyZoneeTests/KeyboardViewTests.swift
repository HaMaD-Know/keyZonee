import UIKit
import XCTest
@testable import KeyZonee

/// Exercises the real UIKit keyboard inside the test host.
@MainActor
final class KeyboardViewTests: XCTestCase {
    private final class Host: KeyboardViewHost {
        var showsGlobeKey = true
        var hasFullAccess = false
        var heights: [CGFloat] = []
        var dismissals = 0

        func attachGlobeKey(_ button: UIButton) {}
        func playClick() {}
        func dismissKeyboard() { dismissals += 1 }
        func keyboardHeightDidChange(_ height: CGFloat) { heights.append(height) }
    }

    private let host = Host()
    private let target = MemoryTextTarget()
    private var window: UIWindow!

    override func setUp() async throws {
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 1200, height: 900))
        window.isHidden = false
    }

    private func makeKeyboard(width: CGFloat = 390, store: SettingsStore? = nil, isDark: Bool = false) -> KeyboardView {
        let store = store ?? SettingsStore(local: MemoryBackend(), shared: nil)
        let view = KeyboardView(target: target, store: store, services: .shared, host: host, isPreview: true)
        view.update(traits: InputTraits(isDark: isDark))
        view.frame = CGRect(x: 0, y: 0, width: width, height: view.preferredHeight(forWidth: width))
        window.addSubview(view)
        view.layoutIfNeeded()
        return view
    }

    private func grid(in view: KeyboardView) throws -> KeyGridView {
        try XCTUnwrap(view.subviews.compactMap { $0 as? KeyGridView }.first)
    }

    private func press(_ id: String, in view: KeyboardView, text: String? = nil) throws {
        let grid = try grid(in: view)
        let key = try XCTUnwrap(grid.frames.first { $0.key.id == id }?.key, id)
        view.keyGrid(grid, didTrigger: key, text: text, repeatCount: 0)
        view.layoutIfNeeded()
    }

    private func visible<View: UIView>(_ type: View.Type, in view: KeyboardView) -> View? {
        view.subviews.compactMap { $0 as? View }.first { !$0.isHidden }
    }

    func testTypingThroughTheRealViews() throws {
        let view = makeKeyboard()
        for id in ["char-h", "char-i", "space", "char-y", "char-o"] { try press(id, in: view) }
        XCTAssertEqual(target.text, "Hi yo")
        try press("backspace", in: view)
        try press("return", in: view)
        XCTAssertEqual(target.text, "Hi y\n")
    }

    func testPagesReturnToLetters() throws {
        let view = makeKeyboard()
        try press("page", in: view)
        XCTAssertNotNil(try grid(in: view).frames.first { $0.key.id == "char-1" })
        try press("more", in: view)
        XCTAssertNotNil(try grid(in: view).frames.first { $0.key.id == "char-€" })
        try press("space", in: view)
        XCTAssertNotNil(try grid(in: view).frames.first { $0.key.id == "char-q" })
    }

    func testFieldTypeSelectsTheNumberPad() throws {
        let view = makeKeyboard()
        view.update(traits: InputTraits(kind: .decimalPad))
        view.layoutIfNeeded()
        XCTAssertEqual(try grid(in: view).frames.first?.key.id, "char-1")
        view.update(traits: InputTraits())
        view.layoutIfNeeded()
        XCTAssertEqual(try grid(in: view).frames.first?.key.id, "char-q")
        try press("emoji", in: view)
        view.update(traits: InputTraits(kind: .numberPad))
        view.layoutIfNeeded()
        XCTAssertFalse(try grid(in: view).isHidden, "a number field needs digits, not emoji")
        XCTAssertEqual(try grid(in: view).frames.first?.key.id, "char-1")
    }

    func testEmojiKeyboardInsertsRecordsAndReturns() throws {
        let store = SettingsStore(local: MemoryBackend(), shared: nil)
        let view = makeKeyboard(store: store)
        try press("emoji", in: view)
        let emoji = try XCTUnwrap(visible(EmojiKeyboardView.self, in: view))
        XCTAssertTrue(try grid(in: view).isHidden)
        view.emojiKeyboard(emoji, didChoose: "👨‍👩‍👧‍👦")
        view.emojiKeyboard(emoji, didChoose: "🍕")
        XCTAssertEqual(target.text, "👨‍👩‍👧‍👦🍕")
        XCTAssertEqual(store.recents.items, ["🍕", "👨‍👩‍👧‍👦"])
        view.emojiKeyboard(emoji, didDeleteWithRepeat: 0)
        XCTAssertEqual(target.text, "👨‍👩‍👧‍👦")
        view.emojiKeyboardDidRequestLetters(emoji)
        XCTAssertNil(visible(EmojiKeyboardView.self, in: view))
    }

    func testRecentsAreNotKeptWhenTurnedOffOrInSecureFields() throws {
        let store = SettingsStore(local: MemoryBackend(), shared: nil)
        let view = makeKeyboard(store: store)
        try press("emoji", in: view)
        let emoji = try XCTUnwrap(visible(EmojiKeyboardView.self, in: view))
        view.update(traits: InputTraits(isSecure: true))
        XCTAssertNil(visible(EmojiKeyboardView.self, in: view), "a new field starts with the letters")
        view.emojiKeyboard(emoji, didChoose: "🍕")
        XCTAssertEqual(store.recents.items, [])
        var settings = store.settings
        settings.recordRecentEmoji = false
        store.settings = settings
        view.update(traits: InputTraits())
        view.reloadPreferences()
        view.emojiKeyboard(emoji, didChoose: "🍕")
        XCTAssertEqual(store.recents.items, [])
    }

    func testEmojiSearchTypesIntoItsOwnField() throws {
        let view = makeKeyboard()
        let normalHeight = view.preferredHeight
        try press("emoji", in: view)
        try XCTUnwrap(visible(EmojiSearchHeaderView.self, in: view)).onActivate?()
        view.layoutIfNeeded()
        XCTAssertEqual(view.preferredHeight, normalHeight + EmojiSearchHeaderView.resultsHeight)
        for letter in "pizza" { try press("char-\(letter)", in: view) }
        XCTAssertEqual(target.text, "", "the query must not reach the host's document")
        let header = try XCTUnwrap(visible(EmojiSearchHeaderView.self, in: view))
        header.onChoose?("🍕")
        XCTAssertEqual(target.text, "🍕")
        try press("return", in: view)
        XCTAssertNotNil(visible(EmojiKeyboardView.self, in: view))
        XCTAssertEqual(view.preferredHeight, normalHeight)
    }

    func testReturnKeyHonoursEnablesReturnKeyAutomatically() throws {
        let view = makeKeyboard()
        view.update(traits: InputTraits(returnKey: .search, returnKeyNeedsText: true))
        view.layoutIfNeeded()
        try press("return", in: view)
        XCTAssertEqual(target.text, "")
        try press("char-a", in: view)
        try press("return", in: view)
        XCTAssertTrue(target.text.hasSuffix("\n"))
    }

    func testLayoutAdaptsWhenTheWidthChanges() throws {
        let view = makeKeyboard(width: 390)
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        for width in [320, 390, 744, 834, 1194, 1376, 390] as [CGFloat] {
            view.frame.size = CGSize(width: width, height: view.preferredHeight(forWidth: width))
            view.setNeedsLayout()
            view.layoutIfNeeded()
            let grid = try grid(in: view)
            XCTAssertEqual(grid.frames.map(\.touchFrame.maxX).max() ?? 0, width, accuracy: 0.5)
            let hasTab = grid.frames.contains { $0.key.action == .tab }
            XCTAssertEqual(hasTab, isPad && width >= 1000, "width \(width)")
        }
    }

    func testHeightPreferenceChangesTheHeight() {
        let store = SettingsStore(local: MemoryBackend(), shared: nil)
        let view = makeKeyboard(store: store)
        let normal = view.preferredHeight
        var settings = store.settings
        settings.heightScale = 1.25
        store.settings = settings
        view.reloadPreferences()
        XCTAssertGreaterThan(view.preferredHeight, normal + 30)
        XCTAssertEqual(host.heights.last, view.preferredHeight)
    }

    func testRepeatedCreationLeavesNothingBehind() throws {
        weak var last: KeyboardView?
        for _ in 0..<30 {
            try autoreleasepool {
                let view = makeKeyboard()
                view.prepareToAppear()
                try press("emoji", in: view)
                view.handleMemoryWarning()
                view.prepareToDisappear()
                view.removeFromSuperview()
                last = view
            }
        }
        // Completion handlers and animations may keep the last one alive for a moment.
        let expectation = expectation(description: "released")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { expectation.fulfill() }
        wait(for: [expectation], timeout: 5)
        XCTAssertNil(last, "a keyboard view is being retained")
    }

    func testKeysAreAccessible() throws {
        let view = makeKeyboard()
        let keys = try grid(in: view).subviews.compactMap { $0 as? KeyView }
        XCTAssertGreaterThan(keys.count, 30)
        for key in keys where key.isAccessibilityElement {
            XCTAssertFalse((key.accessibilityLabel ?? "").isEmpty, key.accessibilityIdentifier ?? "")
            XCTAssertTrue(key.accessibilityTraits.contains(.keyboardKey))
        }
    }

    func testEveryEmojiCategoryIsVisibleOnIPhone() throws {
        for width in [375, 390, 402, 440] as [CGFloat] {
            let bar = EmojiCategoryBar(frame: CGRect(x: 0, y: 0, width: width, height: 40))
            bar.layoutIfNeeded()
            let scroll = try XCTUnwrap(bar.subviews.compactMap { $0 as? UIScrollView }.first)
            let buttons = scroll.subviews.filter { $0.accessibilityIdentifier?.hasPrefix("category-") == true }
            XCTAssertEqual(buttons.count, EmojiCategory.allCases.count)
            for button in buttons {
                XCTAssertTrue(scroll.bounds.insetBy(dx: -0.01, dy: 0).contains(button.frame), "\(width) \(button.accessibilityIdentifier ?? "")")
                XCTAssertGreaterThanOrEqual(button.frame.width, 25)
            }
        }
    }

    /// Saves what every theme really looks like; CI publishes these pictures.
    func testRendersEveryTheme() throws {
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        let width: CGFloat = isPad ? 834 : 390
        for theme in KeyboardTheme.all {
            for isDark in theme.isAdaptive ? [false, true] : [true] {
                let store = SettingsStore(local: MemoryBackend(), shared: nil)
                store.theme = ThemeSelection(themeID: theme.id)
                let view = makeKeyboard(width: width, store: store, isDark: isDark)
                window.overrideUserInterfaceStyle = isDark ? .dark : .light
                let image = UIGraphicsImageRenderer(bounds: view.bounds).image { _ in
                    view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
                }
                XCTAssertGreaterThan(image.size.height, 200)
                let attachment = XCTAttachment(image: image)
                attachment.name = "theme-\(theme.id)-\(isDark ? "dark" : "light")-\(isPad ? "ipad" : "iphone")"
                attachment.lifetime = .keepAlways
                add(attachment)
                view.removeFromSuperview()
            }
        }
    }
}
