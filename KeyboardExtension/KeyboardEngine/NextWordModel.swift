import Foundation

/// Up to six likely successors for common words, memory-mapped like `Lexicon`.
///
/// Layout: "KZB1", context count, successor count, vocabulary count; contexts sorted by trie
/// index as (index, start << 3 | count); UInt16 successor ids; padding to four bytes;
/// vocabulary offsets (count + 1); UTF-8 text.
final class NextWordModel: @unchecked Sendable {
    private let data: Data
    private let contextCount: Int
    private let successorsOffset: Int
    private let offsetsOffset: Int
    private let textOffset: Int

    init?(data: Data) {
        guard data.count >= 16, data.prefix(4) == Data("KZB1".utf8) else { return nil }
        self.data = data
        contextCount = data.littleEndianUInt32(at: 4)
        let successorCount = data.littleEndianUInt32(at: 8)
        let vocabularyCount = data.littleEndianUInt32(at: 12)
        successorsOffset = 16 + contextCount * 8
        offsetsOffset = (successorsOffset + successorCount * 2 + 3) & ~3
        textOffset = offsetsOffset + (vocabularyCount + 1) * 4
        guard data.count >= textOffset else { return nil }
    }

    convenience init?(url: URL) {
        guard let data = try? Data(contentsOf: url, options: .alwaysMapped) else { return nil }
        self.init(data: data)
    }

    /// Likely next words after the word at `nodeIndex` in the lexicon's trie, best first.
    func successors(ofNode nodeIndex: Int) -> [String] {
        var low = 0, high = contextCount
        while low < high {
            let middle = (low + high) / 2
            if data.littleEndianUInt32(at: 16 + middle * 8) < nodeIndex { low = middle + 1 } else { high = middle }
        }
        guard low < contextCount, data.littleEndianUInt32(at: 16 + low * 8) == nodeIndex else { return [] }
        let packed = data.littleEndianUInt32(at: 16 + low * 8 + 4)
        return (0..<(packed & 7)).map { word(data.littleEndianUInt16(at: successorsOffset + ((packed >> 3) + $0) * 2)) }
    }

    private func word(_ identifier: Int) -> String {
        let start = data.littleEndianUInt32(at: offsetsOffset + identifier * 4)
        let end = data.littleEndianUInt32(at: offsetsOffset + identifier * 4 + 4)
        return String(decoding: data[(data.startIndex + textOffset + start)..<(data.startIndex + textOffset + end)], as: UTF8.self)
    }
}
