import Observation
import SwiftUI

/// The app's view of the preferences it shares with the keyboard. Every change is saved
/// immediately.
@MainActor
@Observable
final class AppModel {
    var settings: KeyboardSettings { didSet { if settings != oldValue, !isRefreshing { store.settings = settings } } }
    var themes: ThemeSelection { didSet { if themes != oldValue, !isRefreshing { store.theme = themes } } }
    var favourites: FavouriteEmoji { didSet { if favourites != oldValue, !isRefreshing { store.favourites = favourites } } }
    var recents: RecentEmoji { didSet { if recents != oldValue, !isRefreshing { store.recents = recents } } }

    private(set) var activation: KeyboardActivation
    /// When the keyboard last proved it has Full Access, if it ever did.
    private(set) var lastFullAccess: Date?

    @ObservationIgnored private let store: SettingsStore
    @ObservationIgnored private var isRefreshing = false

    init(store: SettingsStore = .standard) {
        self.store = store
        settings = store.settings
        themes = store.theme
        favourites = store.favourites
        recents = store.recents
        activation = .current()
        lastFullAccess = store.heartbeat?.lastActive
    }

    /// False when this copy was signed without the App Group, so app and keyboard are separate.
    var sharesSettingsWithKeyboard: Bool { store.hasSharedContainer }

    func refresh() {
        isRefreshing = true
        defer { isRefreshing = false }
        settings = store.settings
        themes = store.theme
        favourites = store.favourites
        recents = store.recents
        activation = .current()
        lastFullAccess = store.heartbeat?.lastActive
    }

    /// Always written, even if the app sees no recents, because the keyboard may have its own.
    func clearRecents() {
        store.recents = RecentEmoji()
        recents = RecentEmoji()
    }

    func clearVariantChoices() {
        store.variants = EmojiVariantChoices()
    }
}
