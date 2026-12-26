import Foundation

/// Most-recently-used emoji, newest first, without duplicates.
struct RecentEmoji: Codable, Hashable {
    static let limit = 60

    private(set) var items: [String] = []

    init(_ items: [String] = []) {
        for item in items.reversed() { record(item) }
    }

    mutating func record(_ emoji: String) {
        items.removeAll { $0 == emoji }
        items.insert(emoji, at: 0)
        if items.count > Self.limit { items.removeLast(items.count - Self.limit) }
    }

    mutating func remove(_ emoji: String) {
        items.removeAll { $0 == emoji }
    }

    mutating func clear() { items = [] }
}

/// Emoji and emoji combinations the user pinned, in their own order.
struct FavouriteEmoji: Codable, Hashable {
    static let limit = 200
    /// The longest combination that can be saved as one favourite.
    static let combinationLimit = 6

    private(set) var items: [String] = []

    init(_ items: [String] = []) {
        items.forEach { add($0) }
    }

    func contains(_ emoji: String) -> Bool { items.contains(emoji) }

    /// Adds a single emoji or a combination such as "🎉🥳". Returns false if it was rejected.
    @discardableResult
    mutating func add(_ emoji: String) -> Bool {
        guard EmojiText.isEmojiOnly(emoji), emoji.count <= Self.combinationLimit,
              !items.contains(emoji), items.count < Self.limit else { return false }
        items.append(emoji)
        return true
    }

    mutating func remove(_ emoji: String) {
        items.removeAll { $0 == emoji }
    }

    mutating func toggle(_ emoji: String) {
        if contains(emoji) { remove(emoji) } else { add(emoji) }
    }

    /// Same semantics as SwiftUI's `onMove`: `destination` is an index in the original order.
    mutating func move(from source: IndexSet, to destination: Int) {
        let moving = source.map { items[$0] }
        let before = items.enumerated().filter { $0.offset < destination && !source.contains($0.offset) }
        let after = items.enumerated().filter { $0.offset >= destination && !source.contains($0.offset) }
        items = before.map(\.element) + moving + after.map(\.element)
    }

    mutating func remove(at offsets: IndexSet) {
        items = items.enumerated().filter { !offsets.contains($0.offset) }.map(\.element)
    }
}

/// The variant last chosen for each emoji that supports skin tones, keyed by `EmojiText.baseKey`.
struct EmojiVariantChoices: Codable, Hashable {
    private(set) var choices: [String: String] = [:]

    func choice(for emoji: String) -> String? { choices[EmojiText.baseKey(emoji)] }

    mutating func setChoice(_ variant: String, for emoji: String) {
        choices[EmojiText.baseKey(emoji)] = variant
    }

    mutating func clear() { choices = [:] }
}
