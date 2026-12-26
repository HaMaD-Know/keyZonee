import Foundation

/// The Unicode emoji list, read from one small file per category the first time it is needed.
final class EmojiCatalog: @unchecked Sendable {
    typealias SupportCheck = (_ emoji: String, _ version: Double) -> Bool

    private let isSupported: SupportCheck
    private let lock = NSLock()
    private var loaded: [EmojiCategory: [EmojiItem]] = [:]

    /// - Parameter isSupported: decides whether this device can draw an emoji.
    init(isSupported: @escaping SupportCheck = { _, _ in true }) {
        self.isSupported = isSupported
    }

    func items(in category: EmojiCategory) -> [EmojiItem] {
        if let cached = lock.withLock({ loaded[category] }) { return cached }
        guard let text = KeyboardResources.text("emoji_\(category.rawValue)") else { return [] }
        let items = Self.parse(text, isSupported: isSupported)
        lock.withLock { loaded[category] = items }
        return items
    }

    /// Finds the entry for an emoji or any of its variants.
    func item(for emoji: String) -> EmojiItem? {
        let key = EmojiText.baseKey(emoji)
        for category in EmojiCategory.unicode {
            if let match = items(in: category).first(where: {
                $0.emoji == emoji || EmojiText.baseKey($0.emoji) == key || $0.variants.contains(emoji)
            }) { return match }
        }
        return nil
    }

    /// Frees the parsed categories; they are read again on demand.
    func purge() {
        lock.withLock { loaded = [:] }
    }

    static func parse(_ text: String, isSupported: SupportCheck) -> [EmojiItem] {
        text.split(separator: "\n").compactMap { line in
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard fields.count == 4, let version = Double(fields[1]) else { return nil }
            let emoji = String(fields[0])
            guard isSupported(emoji, version) else { return nil }
            let variants = fields[3].split(separator: " ").compactMap { entry -> String? in
                let parts = entry.split(separator: "|")
                let variant = String(parts[0])
                let variantVersion = parts.count > 1 ? Double(parts[1]) ?? version : version
                return isSupported(variant, variantVersion) ? variant : nil
            }
            return EmojiItem(emoji: emoji, name: String(fields[2]), variants: variants)
        }
    }
}
