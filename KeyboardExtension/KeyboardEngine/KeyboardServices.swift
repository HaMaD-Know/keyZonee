import UIKit

/// The emoji search index, created on first use and droppable under memory pressure.
final class EmojiSearchService: @unchecked Sendable {
    private let lock = NSLock()
    private var cached: EmojiSearchIndex?

    /// Reads the index if necessary. Call from a background queue.
    var index: EmojiSearchIndex? {
        lock.withLock {
            if cached == nil { cached = EmojiSearchIndex() }
            return cached
        }
    }

    func purge() { lock.withLock { cached = nil } }
}

/// Data shared by every keyboard instance in this process. iOS creates a new view controller
/// each time the keyboard appears but often keeps the process, so loading once matters.
@MainActor
final class KeyboardServices {
    static let shared = KeyboardServices()

    let catalog = EmojiCatalog(isSupported: EmojiSupport.isSupported)
    let emojiSearch = EmojiSearchService()
    private(set) var suggestionEngine: SuggestionEngine?

    /// Serial, so requests finish in order and never compete with the main thread.
    private let queue = DispatchQueue(label: "com.keyzonee.language", qos: .userInitiated)
    private var waiting: [(SuggestionEngine) -> Void] = []
    private var isLoading = false
    private let checker = UITextChecker()
    private let checkerLanguage = UITextChecker.availableLanguages.first { $0 == "en_US" }
        ?? UITextChecker.availableLanguages.first { $0.hasPrefix("en") }

    /// Calls `completion` once the word list is ready, immediately if it already is.
    func loadLanguage(_ completion: @escaping (SuggestionEngine) -> Void) {
        if let suggestionEngine { return completion(suggestionEngine) }
        waiting.append(completion)
        guard !isLoading else { return }
        isLoading = true
        let emojiSearch = self.emojiSearch
        queue.async {
            var engine: SuggestionEngine?
            if let url = KeyboardResources.locate("lexicon_en", "bin"), let lexicon = Lexicon(url: url) {
                let nextWords = KeyboardResources.locate("nextword_en", "bin").flatMap(NextWordModel.init(url:))
                engine = SuggestionEngine(lexicon: lexicon, nextWords: nextWords) { emojiSearch.index?.suggestion(for: $0) }
            }
            DispatchQueue.main.async {
                self.isLoading = false
                self.suggestionEngine = engine
                let callbacks = self.waiting
                self.waiting = []
                if let engine { callbacks.forEach { $0(engine) } }
            }
        }
    }

    func suggestions(for request: SuggestionRequest, completion: @escaping ([Suggestion]) -> Void) {
        guard let engine = suggestionEngine else { return completion([]) }
        queue.async {
            let suggestions = engine.suggestions(for: request)
            DispatchQueue.main.async {
                completion(self.removingUnneededCorrection(from: suggestions, engine: engine))
            }
        }
    }

    /// `UITextChecker` has to be used on the main thread, so it gets its say here.
    private func removingUnneededCorrection(from suggestions: [Suggestion], engine: SuggestionEngine) -> [Suggestion] {
        guard let typed = suggestions.first(where: { $0.kind == .typed })?.text,
              let correction = suggestions.first(where: { $0.kind == .correction })?.text,
              !engine.isCertain(correction, for: typed), isKnownWord(typed) else { return suggestions }
        return suggestions.filter { $0.kind != .typed && $0.kind != .correction }
    }

    func search(_ query: String, limit: Int, completion: @escaping ([String]) -> Void) {
        let service = emojiSearch
        queue.async {
            let results = service.index?.search(query, limit: limit) { EmojiSupport.isRenderable($0) } ?? []
            DispatchQueue.main.async { completion(results) }
        }
    }

    /// Whether the system's own English dictionary accepts a word.
    func isKnownWord(_ word: String) -> Bool {
        guard let checkerLanguage else { return false }
        let range = NSRange(location: 0, length: word.utf16.count)
        return checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false,
                                             language: checkerLanguage).location == NSNotFound
    }

    /// Frees everything that can be rebuilt on demand.
    func purgeCaches() {
        catalog.purge()
        emojiSearch.purge()
    }
}
