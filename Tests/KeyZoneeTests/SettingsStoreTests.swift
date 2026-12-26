import XCTest
@testable import KeyZonee

final class SettingsStoreTests: XCTestCase {
    private var clock = Date(timeIntervalSinceReferenceDate: 0)

    private func makeStore(local: SettingsBackend, shared: SettingsBackend?) -> SettingsStore {
        SettingsStore(local: local, shared: shared, now: { [unowned self] in
            clock.addTimeInterval(1)
            return clock
        })
    }

    func testDefaultsAreSafe() {
        let store = makeStore(local: MemoryBackend(), shared: nil)
        XCTAssertEqual(store.settings, KeyboardSettings())
        XCTAssertEqual(store.theme, ThemeSelection())
        XCTAssertEqual(store.recents.items, [])
        XCTAssertFalse(store.settings.haptics, "haptics need Full Access, so they are opt-in")
    }

    func testValuesPersistOnDisk() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let backend = FileBackend(directory: directory)
        var settings = KeyboardSettings()
        settings.autocorrection = false
        settings.preferredSkinTone = .mediumDark
        settings.heightScale = 1.1
        makeStore(local: backend, shared: nil).settings = settings
        makeStore(local: backend, shared: nil).favourites = FavouriteEmoji(["🍕", "👨‍👩‍👧‍👦"])

        let reopened = makeStore(local: FileBackend(directory: directory), shared: nil)
        XCTAssertEqual(reopened.settings, settings)
        XCTAssertEqual(reopened.favourites.items, ["🍕", "👨‍👩‍👧‍👦"])
    }

    func testAppChangesReachTheKeyboard() {
        let shared = MemoryBackend()
        let app = makeStore(local: MemoryBackend(), shared: shared)
        let keyboard = makeStore(local: MemoryBackend(), shared: shared)
        app.theme = ThemeSelection(themeID: "ocean")
        XCTAssertEqual(keyboard.theme.themeID, "ocean")
        XCTAssertEqual(app.lastSharedWriteSucceeded, true)
    }

    func testKeyboardWithoutFullAccessKeepsWorkingLocally() {
        let shared = MemoryBackend()
        let app = makeStore(local: MemoryBackend(), shared: shared)
        let keyboard = makeStore(local: MemoryBackend(), shared: shared)
        app.theme = ThemeSelection(themeID: "ocean")

        shared.isReadOnly = true
        keyboard.theme = ThemeSelection(themeID: "purple")
        XCTAssertEqual(keyboard.lastSharedWriteSucceeded, false)
        XCTAssertEqual(keyboard.theme.themeID, "purple", "the newer local choice wins")
        XCTAssertEqual(app.theme.themeID, "ocean", "the app cannot see it")

        shared.isReadOnly = false
        app.theme = ThemeSelection(themeID: "glass")
        XCTAssertEqual(keyboard.theme.themeID, "glass", "a newer change in the app wins again")
    }

    func testDocumentsAreReconciledIndependently() {
        let shared = MemoryBackend()
        let app = makeStore(local: MemoryBackend(), shared: shared)
        let keyboard = makeStore(local: MemoryBackend(), shared: shared)
        shared.isReadOnly = true
        keyboard.recents = RecentEmoji(["😀"])
        shared.isReadOnly = false
        app.favourites = FavouriteEmoji(["🍕"])
        XCTAssertEqual(keyboard.recents.items, ["😀"])
        XCTAssertEqual(keyboard.favourites.items, ["🍕"])
        app.recents = RecentEmoji()
        XCTAssertEqual(keyboard.recents.items, [], "clearing recents in the app reaches the keyboard")
    }

    func testMissingAndInvalidFieldsFallBackToDefaults() throws {
        let json = #"{"autocorrection":false,"keySize":"gigantic","heightScale":40,"futureOption":1}"#
        let settings = try JSONDecoder().decode(KeyboardSettings.self, from: Data(json.utf8))
        XCTAssertFalse(settings.autocorrection)
        XCTAssertEqual(settings.keySize, .standard)
        XCTAssertEqual(settings.heightScale, KeyboardSettings.heightScaleRange.upperBound)
        XCTAssertTrue(settings.predictions)
    }

    func testDamagedFilesAreIgnored() throws {
        let backend = MemoryBackend()
        try backend.write(Data("not json".utf8), to: "settings")
        XCTAssertEqual(makeStore(local: backend, shared: nil).settings, KeyboardSettings())
    }

    func testStoredDocumentsNeverIncludeTypedText() {
        // The complete list of what KeyZonee can persist. Adding to it needs a privacy review.
        XCTAssertEqual(SettingsStore.Document.allCases.map(\.rawValue),
                       ["settings", "theme", "recents", "favourites", "variants", "heartbeat"])
    }

    func testRenamedAppGroupsAreTriedFirst() {
        let info: [String: Any] = ["ALTAppGroups": ["group.other", "group.com.keyzonee.app.TEAM"]]
        XCTAssertEqual(AppGroup.candidateIdentifiers(infoDictionary: info),
                       ["group.com.keyzonee.app.TEAM", "group.other", "group.com.keyzonee.app"])
        XCTAssertEqual(AppGroup.candidateIdentifiers(infoDictionary: nil), ["group.com.keyzonee.app"])
    }
}
