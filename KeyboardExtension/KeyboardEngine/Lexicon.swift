import Foundation

/// A read-only word list stored as a trie and memory-mapped, so its pages do not count
/// towards the keyboard's small memory allowance. Built by Scripts/build_data.py.
///
/// Layout: "KZL1", node count, word count, then 8-byte nodes in breadth-first order:
/// character, flags, word frequency, best frequency in the subtree, first child (UInt32).
final class Lexicon: @unchecked Sendable {
    struct Entry: Hashable {
        let word: String
        /// Logarithmic frequency from 1 (rare) to 255 (most common).
        let frequency: Int
        let isCapitalized: Bool

        var display: String { isCapitalized ? word.capitalizingFirstLetter() : word }
    }

    struct Correction {
        let entry: Entry
        /// Weighted edit distance from the typed word. One ordinary mistake costs about 1.
        let cost: Double
    }

    private struct Flags {
        static let terminal: UInt8 = 1
        static let capitalize: UInt8 = 2
        static let neverSuggest: UInt8 = 4
        static let lastSibling: UInt8 = 8
    }

    private struct Node {
        let character: UInt8
        let flags: UInt8
        let frequency: UInt8
        let best: UInt8
        let firstChild: Int
        var isWord: Bool { flags & Flags.terminal != 0 }
        var isSuggestible: Bool { isWord && flags & Flags.neverSuggest == 0 }
        var isLastSibling: Bool { flags & Flags.lastSibling != 0 }
    }

    static let maximumWordLength = 24
    private static let headerSize = 12
    private static let nodeSize = 8

    private let data: Data
    private let nodeCount: Int
    let wordCount: Int

    init?(data: Data) {
        guard data.count >= Self.headerSize, data.prefix(4) == Data("KZL1".utf8) else { return nil }
        self.data = data
        nodeCount = data.littleEndianUInt32(at: 4)
        wordCount = data.littleEndianUInt32(at: 8)
        guard nodeCount > 0, data.count == Self.headerSize + nodeCount * Self.nodeSize else { return nil }
    }

    convenience init?(url: URL) {
        guard let data = try? Data(contentsOf: url, options: .alwaysMapped) else { return nil }
        self.init(data: data)
    }

    // MARK: Lookup

    func contains(_ word: String) -> Bool { entry(for: word) != nil }

    func entry(for word: String) -> Entry? {
        guard let index = nodeIndex(for: word) else { return nil }
        return withNodes { nodes in
            let node = nodes[index]
            guard node.isWord else { return nil }
            return Entry(word: Self.normalize(word), frequency: Int(node.frequency),
                         isCapitalized: node.flags & Flags.capitalize != 0)
        }
    }

    /// The trie position of a prefix or word; also the key used by `NextWordModel`.
    func nodeIndex(for text: String) -> Int? {
        let characters = Array(Self.normalize(text).utf8)
        guard !characters.isEmpty, characters.count <= Self.maximumWordLength else { return nil }
        return withNodes { nodes in
            var index = 0
            for character in characters {
                guard let next = nodes.child(of: index, matching: character) else { return nil }
                index = next
            }
            return index
        }
    }

    static func normalize(_ word: String) -> String {
        word.lowercased().replacingOccurrences(of: "’", with: "'")
    }

    // MARK: Completion

    /// The most frequent words starting with `prefix`, best first, excluding `prefix` itself.
    func completions(for prefix: String, limit: Int) -> [Entry] {
        guard limit > 0, let start = nodeIndex(for: prefix) else { return [] }
        let head = Array(Self.normalize(prefix).utf8)
        return withNodes { nodes in
            // Best-first search: every subtree is ranked by its most frequent word, so the
            // first `limit` words taken from the queue are the overall winners.
            struct Candidate { var priority: UInt8; var index: Int; var suffix: [UInt8]; var isWord: Bool }
            var queue = nodes.children(of: start).map {
                Candidate(priority: nodes[$0].best, index: $0, suffix: [nodes[$0].character], isWord: false)
            }
            var results: [Entry] = []
            while results.count < limit, !queue.isEmpty {
                var top = 0
                for i in queue.indices.dropFirst()
                where queue[i].priority > queue[top].priority
                    || (queue[i].priority == queue[top].priority && queue[i].isWord && !queue[top].isWord) {
                    top = i
                }
                let candidate = queue.remove(at: top)
                guard candidate.priority > 0 else { break }
                let node = nodes[candidate.index]
                if candidate.isWord {
                    results.append(Entry(
                        word: String(decoding: head + candidate.suffix, as: UTF8.self),
                        frequency: Int(node.frequency),
                        isCapitalized: node.flags & Flags.capitalize != 0))
                    continue
                }
                if node.isSuggestible {
                    queue.append(Candidate(priority: node.frequency, index: candidate.index,
                                           suffix: candidate.suffix, isWord: true))
                }
                for child in nodes.children(of: candidate.index) {
                    queue.append(Candidate(priority: nodes[child].best, index: child,
                                           suffix: candidate.suffix + [nodes[child].character], isWord: false))
                }
            }
            return results
        }
    }

    // MARK: Correction

    /// Words within `maximumCost` weighted edits of `typed`, cheapest first.
    func corrections(for typed: String, maximumCost: Double, limit: Int) -> [Correction] {
        let word = Array(Self.normalize(typed).utf8)
        guard !word.isEmpty, word.count <= Self.maximumWordLength else { return [] }
        let columns = word.count + 1
        let depthLimit = min(word.count + 3, Self.maximumWordLength + 3)
        // One row of edit distances per trie depth.
        var table = [Double](repeating: 0, count: (depthLimit + 1) * columns)
        var path = [UInt8](repeating: 0, count: depthLimit + 1)
        var found: [Correction] = []

        withNodes { nodes in
            table.withUnsafeMutableBufferPointer { rows in
                for column in 1..<columns {
                    rows[column] = rows[column - 1] + EditCost.extra(word, at: column - 1)
                }
                func visit(_ index: Int, depth: Int) {
                    let node = nodes[index]
                    let character = node.character
                    path[depth] = character
                    let row = depth * columns, above = row - columns
                    rows[row] = rows[above] + EditCost.missing(character, after: depth > 1 ? path[depth - 1] : nil)
                    var minimum = rows[row]
                    for column in 1..<columns {
                        let typedCharacter = word[column - 1]
                        var cost = rows[above + column - 1]
                            + EditCost.substitute(typedCharacter, for: character, isFirst: column == 1 && depth == 1)
                        cost = min(cost, rows[row + column - 1] + EditCost.extra(word, at: column - 1))
                        cost = min(cost, rows[above + column]
                            + EditCost.missing(character, after: depth > 1 ? path[depth - 1] : nil))
                        if depth > 1, column > 1, typedCharacter == path[depth - 1], word[column - 2] == character,
                           typedCharacter != character {
                            cost = min(cost, rows[above - columns + column - 2] + EditCost.transpose)
                        }
                        rows[row + column] = cost
                        minimum = min(minimum, cost)
                    }
                    let total = rows[row + columns - 1]
                    if node.isSuggestible, total <= maximumCost {
                        found.append(Correction(
                            entry: Entry(word: String(decoding: path[1...depth], as: UTF8.self),
                                         frequency: Int(node.frequency),
                                         isCapitalized: node.flags & Flags.capitalize != 0),
                            cost: total))
                    }
                    // A transposition can still lower the next row, hence the small allowance.
                    guard depth < depthLimit, minimum <= maximumCost + EditCost.transpose else { return }
                    nodes.forEachChild(of: index) { visit($0, depth: depth + 1) }
                }
                nodes.forEachChild(of: 0) { visit($0, depth: 1) }
            }
        }
        found.sort { ($0.cost, -$0.entry.frequency, $0.entry.word) < ($1.cost, -$1.entry.frequency, $1.entry.word) }
        return Array(found.prefix(limit))
    }

    // MARK: Raw access

    private struct Nodes {
        let base: UnsafeRawPointer

        subscript(index: Int) -> Node {
            let p = base + Lexicon.headerSize + index * Lexicon.nodeSize
            return Node(
                character: p.load(as: UInt8.self),
                flags: p.load(fromByteOffset: 1, as: UInt8.self),
                frequency: p.load(fromByteOffset: 2, as: UInt8.self),
                best: p.load(fromByteOffset: 3, as: UInt8.self),
                firstChild: Int(UInt32(littleEndian: p.loadUnaligned(fromByteOffset: 4, as: UInt32.self))))
        }

        func forEachChild(of index: Int, _ body: (Int) -> Void) {
            var child = self[index].firstChild
            guard child != 0 else { return }
            while true {
                body(child)
                if self[child].isLastSibling { return }
                child += 1
            }
        }

        func children(of index: Int) -> [Int] {
            var result: [Int] = []
            forEachChild(of: index) { result.append($0) }
            return result
        }

        func child(of index: Int, matching character: UInt8) -> Int? {
            var child = self[index].firstChild
            guard child != 0 else { return nil }
            while true {
                let node = self[child]
                if node.character == character { return child }
                if node.isLastSibling { return nil }
                child += 1
            }
        }
    }

    private func withNodes<Result>(_ body: (Nodes) -> Result) -> Result {
        data.withUnsafeBytes { body(Nodes(base: $0.baseAddress!)) }
    }
}

/// Costs of typing mistakes, tuned for a touch keyboard.
enum EditCost {
    static let transpose = 0.6
    private static let apostrophe = UInt8(ascii: "'")

    private static let positions: [UInt8: (x: Double, y: Double)] = {
        var result: [UInt8: (Double, Double)] = [:]
        for (row, letters) in ["qwertyuiop", "asdfghjkl", "zxcvbnm"].enumerated() {
            let offset = [0, 0.5, 1.5][row]
            for (column, letter) in letters.utf8.enumerated() {
                result[letter] = (Double(column) + offset, Double(row))
            }
        }
        return result
    }()

    /// `adjacency[a * 256 + b]` is true when the keys touch on a QWERTY keyboard.
    private static let adjacency: [Bool] = {
        var table = [Bool](repeating: false, count: 65536)
        for (a, p) in positions {
            for (b, q) in positions where a != b {
                table[Int(a) << 8 | Int(b)] = abs(p.x - q.x) <= 1.01 && abs(p.y - q.y) <= 1
            }
        }
        return table
    }()

    static func areAdjacent(_ a: UInt8, _ b: UInt8) -> Bool { adjacency[Int(a) << 8 | Int(b)] }

    private static func isVowel(_ c: UInt8) -> Bool {
        switch c {
        case UInt8(ascii: "a"), UInt8(ascii: "e"), UInt8(ascii: "i"), UInt8(ascii: "o"), UInt8(ascii: "u"): return true
        default: return false
        }
    }

    static func substitute(_ typed: UInt8, for intended: UInt8, isFirst: Bool) -> Double {
        if typed == intended { return 0 }
        var cost = 1.0
        if areAdjacent(typed, intended) {
            cost = 0.65
        } else if isVowel(typed), isVowel(intended) {
            cost = 0.8
        }
        // People rarely get the first letter wrong.
        return isFirst ? cost + 0.35 : cost
    }

    /// The typed word contains a letter it should not.
    static func extra(_ word: [UInt8], at index: Int) -> Double {
        let typed = word[index]
        if typed == apostrophe { return 0.4 }
        if index > 0 {
            if word[index - 1] == typed { return 0.5 }
            if areAdjacent(word[index - 1], typed) { return 0.8 }
        }
        return 0.95
    }

    /// The typed word lacks a letter it should have.
    static func missing(_ character: UInt8, after previous: UInt8?) -> Double {
        if character == apostrophe { return 0.25 }
        return character == previous ? 0.5 : 0.9
    }
}

extension Data {
    func littleEndianUInt32(at offset: Int) -> Int {
        withUnsafeBytes { Int(UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self))) }
    }

    func littleEndianUInt16(at offset: Int) -> Int {
        withUnsafeBytes { Int(UInt16(littleEndian: $0.loadUnaligned(fromByteOffset: offset, as: UInt16.self))) }
    }
}

extension String {
    func capitalizingFirstLetter() -> String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}
