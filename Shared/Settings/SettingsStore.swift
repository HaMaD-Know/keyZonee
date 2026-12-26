import Foundation

/// A value plus the moment it was last changed, so two copies can be reconciled.
struct Stamped<Value: Codable>: Codable {
    var value: Value
    var modifiedAt: Date
}

/// Written by the keyboard when it has Full Access, so the app can report its status.
/// It never contains anything about what was typed.
struct KeyboardHeartbeat: Codable, Hashable {
    var lastActive: Date
}

/// Loads and saves KeyZonee's preferences.
///
/// Each process always keeps its own local copy. The App Group container is a second copy
/// used to pass changes between the app and the keyboard. iOS lets a keyboard without Full
/// Access read that container but not write to it, so for every document the most recently
/// modified copy wins, and a failed shared write only means the other process will not see
/// the change.
final class SettingsStore {
    enum Document: String, CaseIterable {
        case settings, theme, recents, favourites, variants, heartbeat
    }

    private let local: SettingsBackend
    private let shared: SettingsBackend?
    private let now: () -> Date

    /// Result of the most recent attempt to write to the shared container.
    private(set) var lastSharedWriteSucceeded: Bool?

    init(local: SettingsBackend, shared: SettingsBackend?, now: @escaping () -> Date = Date.init) {
        self.local = local
        self.shared = shared
        self.now = now
    }

    /// The store backed by this process's sandbox and, if it was signed in, the App Group.
    static let standard: SettingsStore = {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return SettingsStore(
            local: FileBackend(directory: support.appendingPathComponent("KeyZonee", isDirectory: true)),
            shared: AppGroup.containerURL.map {
                FileBackend(directory: $0.appendingPathComponent("KeyZonee", isDirectory: true))
            }
        )
    }()

    var hasSharedContainer: Bool { shared != nil }

    var settings: KeyboardSettings {
        get { load(.settings) ?? KeyboardSettings() }
        set { save(newValue, to: .settings) }
    }

    var theme: ThemeSelection {
        get { load(.theme) ?? ThemeSelection() }
        set { save(newValue, to: .theme) }
    }

    var recents: RecentEmoji {
        get { load(.recents) ?? RecentEmoji() }
        set { save(newValue, to: .recents) }
    }

    var favourites: FavouriteEmoji {
        get { load(.favourites) ?? FavouriteEmoji() }
        set { save(newValue, to: .favourites) }
    }

    var variants: EmojiVariantChoices {
        get { load(.variants) ?? EmojiVariantChoices() }
        set { save(newValue, to: .variants) }
    }

    var heartbeat: KeyboardHeartbeat? { load(.heartbeat) }

    func recordHeartbeat() {
        save(KeyboardHeartbeat(lastActive: now()), to: .heartbeat)
    }

    private func load<Value: Codable>(_ document: Document) -> Value? {
        let copies = [local, shared].compactMap { backend -> Stamped<Value>? in
            guard let data = backend?.read(document.rawValue) else { return nil }
            return try? JSONDecoder().decode(Stamped<Value>.self, from: data)
        }
        return copies.max { $0.modifiedAt < $1.modifiedAt }?.value
    }

    private func save<Value: Codable>(_ value: Value, to document: Document) {
        let stamped = Stamped(value: value, modifiedAt: now())
        guard let data = try? JSONEncoder().encode(stamped) else { return }
        try? local.write(data, to: document.rawValue)
        guard let shared else { return }
        do {
            try shared.write(data, to: document.rawValue)
            lastSharedWriteSucceeded = true
        } catch {
            lastSharedWriteSucceeded = false
        }
    }
}
