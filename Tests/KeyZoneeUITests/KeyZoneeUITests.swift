import XCTest

/// Drives the installed app and the real keyboard extension, the way a person would: the
/// keyboard is added in Settings, chosen with the globe key and used in ordinary text fields.
final class KeyZoneeUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
    }

    // MARK: App

    func testAppScreens() {
        app.launch()
        XCTAssertTrue(app.staticTexts["activation-status"].waitForExistence(timeout: 20))
        snapshot("app-home")

        openTab("Themes")
        XCTAssertTrue(app.buttons["theme-card-ocean"].waitForExistence(timeout: 10))
        app.buttons["theme-card-ocean"].tap()
        snapshot("app-themes")
        let customise = app.buttons["customise-theme"]
        scroll(to: customise)
        customise.tap()
        XCTAssertTrue(app.navigationBars["Customise Ocean"].waitForExistence(timeout: 10))
        snapshot("app-theme-editor")
        app.navigationBars.buttons.firstMatch.tap()

        openTab("Emoji")
        XCTAssertTrue(app.buttons["add-favourite"].waitForExistence(timeout: 10))
        openTab("Keyboard")
        XCTAssertTrue(app.switches["Autocorrection"].waitForExistence(timeout: 10))
        snapshot("app-keyboard-settings")
        openTab("About")
        XCTAssertTrue(app.staticTexts["app-version"].waitForExistence(timeout: 10))
        app.buttons["Privacy policy"].tap()
        XCTAssertTrue(app.navigationBars["Privacy policy"].waitForExistence(timeout: 10))

        // Leave the default theme behind for the other tests.
        openTab("Themes")
        scroll(to: app.buttons["theme-card-system"])
        app.buttons["theme-card-system"].tap()
    }

    // MARK: Keyboard extension

    func testKeyboardExtensionInRealTextFields() throws {
        try enableKeyboard()
        app.launch()
        XCTAssertTrue(app.staticTexts["activation-status"].waitForExistence(timeout: 20))
        // A wrong status should not hide what the rest of the test has to say.
        continueAfterFailure = true
        XCTAssertEqual(app.staticTexts["activation-status"].label, "Keyboard is enabled")
        continueAfterFailure = false

        let field = try openTypingField()
        try switchToKeyZonee()
        snapshot("extension-letters")

        type("hello")
        expect(field, "Hello")
        key("space").tap()
        type("teh")
        key("space").tap()
        expect(field, "Hello the ")
        key("backspace").tap()
        expect(field, "Hello teh")
        key("space").tap()

        key("page").tap()
        snapshot("extension-numbers")
        type("42")
        key("page").tap()
        expect(field, "Hello teh 42")

        // Accented letters appear after touching and holding.
        key("char-e").press(forDuration: 0.9)
        expect(field, "Hello teh 42e")

        key("emoji").tap()
        let grinning = element("emoji-😀")
        XCTAssertTrue(grinning.waitForExistence(timeout: 10))
        snapshot("extension-emoji")
        grinning.tap()
        expect(field, "Hello teh 42e😀")

        element("emoji-search").tap()
        XCTAssertTrue(key("char-p").waitForExistence(timeout: 10))
        type("pizza")
        let pizza = element("emoji-🍕")
        XCTAssertTrue(pizza.waitForExistence(timeout: 10))
        snapshot("extension-emoji-search")
        pizza.tap()
        expect(field, "Hello teh 42e😀🍕")
        element("emoji-search-done").tap()
        element("emoji-letters").tap()
        key("backspace").tap()
        expect(field, "Hello teh 42e😀")

        element("quick-settings").tap()
        XCTAssertTrue(element("theme-midnight").waitForExistence(timeout: 10))
        element("theme-midnight").tap()
        snapshot("extension-quick-settings")
        element("quick-settings-done").tap()
        XCTAssertTrue(key("char-q").waitForExistence(timeout: 10))
        snapshot("extension-midnight")

        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(key("char-q").waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1.5)
        snapshot("extension-landscape")
        type("ok")
        expect(field, "Hello teh 42e😀ok")
        XCUIDevice.shared.orientation = .portrait
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertTrue(key("char-q").isHittable)
    }

    func testFieldTypesAndRepeatedSwitching() throws {
        try enableKeyboard()
        app.launch()
        _ = try openTypingField()
        try switchToKeyZonee()

        // Keep going after a lost key press, to learn whether later ones arrive.
        continueAfterFailure = true
        let email = app.textFields["email-field"], address = app.textFields["url-field"]
        let letters = "abcdef"
        for (index, letter) in letters.enumerated() {
            let expected = String(letters.prefix(index + 1))
            email.tap()
            XCTAssertTrue(key("char-@").waitForExistence(timeout: 10))
            type(String(letter))
            expect(email, expected)
            address.tap()
            XCTAssertTrue(key("char-.com").waitForExistence(timeout: 10))
            XCTAssertGreaterThan(key("space").frame.width, key("char-q").frame.width)
            type(String(letter))
            expect(address, expected)
        }
        snapshot("extension-url")
    }

    // MARK: Steps

    private func enableKeyboard() throws {
        app.launch()
        let status = app.staticTexts["activation-status"]
        XCTAssertTrue(status.waitForExistence(timeout: 30))
        if status.label == "Keyboard is enabled" { return }

        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        for title in ["General", "Keyboard", "Keyboards", "Add New Keyboard"] {
            // The list of keyboards already has KeyZonee when an earlier test added it.
            if title == "Add New Keyboard", row("KeyZonee", in: settings).waitForExistence(timeout: 3) {
                return settings.terminate()
            }
            try tapRow(title, in: settings)
        }
        try tapRow("KeyZonee", in: settings)
        XCTAssertTrue(row("KeyZonee", in: settings).waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 2)
        snapshot("settings-keyboards")
        settings.terminate()
    }

    /// A list row, never the page title: iOS calls the page that holds the Keyboards row “Keyboards” too.
    private func row(_ title: String, in settings: XCUIApplication) -> XCUIElement {
        let label = NSPredicate(format: "label BEGINSWITH %@ AND identifier != 'BackButton'", title)
        let candidates = [
            settings.cells.matching(label).firstMatch,
            settings.cells.descendants(matching: .any).matching(label).firstMatch,
            settings.buttons.matching(label).firstMatch
        ]
        return candidates.first(where: \.exists) ?? candidates[0]
    }

    private func tapRow(_ title: String, in settings: XCUIApplication) throws {
        _ = settings.cells.firstMatch.waitForExistence(timeout: 20)
        Thread.sleep(forTimeInterval: 1.5)
        for _ in 0..<7 {
            let target = row(title, in: settings)
            if target.waitForExistence(timeout: 2), target.isHittable { return target.tap() }
            settings.swipeUp()
        }
        attach(settings.debugDescription, named: "settings-hierarchy")
        snapshot("settings-stuck")
        XCTFail("could not find “\(title)” in Settings")
    }

    private func openTypingField() throws -> XCUIElement {
        let link = app.buttons["open-typing-test"]
        XCTAssertTrue(app.staticTexts["activation-status"].waitForExistence(timeout: 20))
        scroll(to: link)
        link.tap()
        let field = app.descendants(matching: .any)["typing-field"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        return field
    }

    /// Picks KeyZonee from the menu behind the globe key, or steps through the keyboards.
    private func switchToKeyZonee() throws {
        for attempt in 0..<6 {
            if key("char-q").waitForExistence(timeout: 5) { return }
            let tip = app.buttons["Continue"]
            if tip.exists { tip.tap() }
            let globe = app.buttons.matching(NSPredicate(format: "label IN {'Next keyboard', 'Next Keyboard', 'ABC', 'letters'}")).firstMatch
            guard globe.waitForExistence(timeout: 6) else { break }
            guard attempt == 0 else { globe.tap(); continue }
            snapshot("system-keyboard")
            globe.press(forDuration: 1.2)
            let choice = app.tables.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'KeyZonee'")).firstMatch
            if choice.waitForExistence(timeout: 4) { snapshot("globe-menu"); choice.tap() }
        }
        if key("char-q").waitForExistence(timeout: 5) { return }
        attach(app.debugDescription, named: "keyboard-hierarchy")
        snapshot("switch-failed")
        XCTFail("KeyZonee did not appear")
    }

    private func type(_ text: String) {
        for character in text { key("char-\(character)").tap() }
    }

    private func key(_ id: String) -> XCUIElement { element(id) }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Checks what was typed, not how fast: a busy test machine can delay the app by many seconds.
    private func expect(_ field: XCUIElement, _ text: String, file: StaticString = #filePath, line: UInt = #line) {
        let matches = NSPredicate(format: "value == %@", text)
        let result = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: matches, object: field)], timeout: 45)
        if result != .completed {
            snapshot("unexpected-text")
            XCTFail("expected “\(text)” but the field contains “\(field.value as? String ?? "nil")”", file: file, line: line)
        }
    }

    private func openTab(_ name: String) {
        let button = app.buttons.matching(NSPredicate(format: "label == %@", name)).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10), name)
        button.tap()
    }

    private func scroll(to element: XCUIElement) {
        for step in 0..<16 {
            if element.exists, element.isHittable { return }
            if step < 8 { app.swipeUp(velocity: .slow) } else { app.swipeDown(velocity: .slow) }
        }
    }

    private func snapshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func attach(_ text: String, named name: String) {
        let attachment = XCTAttachment(string: text)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
