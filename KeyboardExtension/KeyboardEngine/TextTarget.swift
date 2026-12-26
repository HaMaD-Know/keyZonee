import Foundation

/// The text field being edited. The keyboard extension wraps `UITextDocumentProxy` in this;
/// the in-app preview and the tests use simple in-memory documents.
@MainActor
protocol TextTarget: AnyObject {
    /// Text before the cursor. Hosts usually supply only the current paragraph or less.
    var textBefore: String { get }
    var textAfter: String { get }
    var hasSelection: Bool { get }
    /// Whether the document contains any text at all.
    var hasText: Bool { get }

    func insert(_ text: String)
    func deleteBackward()
    func moveCursor(by offset: Int)
}

/// An in-memory document with a cursor.
@MainActor
final class MemoryTextTarget: TextTarget {
    private(set) var textBefore = ""
    private(set) var textAfter = ""
    var onChange: (() -> Void)?

    init(_ before: String = "", after: String = "") {
        textBefore = before
        textAfter = after
    }

    var text: String { textBefore + textAfter }
    var hasSelection: Bool { false }
    var hasText: Bool { !text.isEmpty }

    func insert(_ text: String) {
        textBefore += text
        onChange?()
    }

    func deleteBackward() {
        guard !textBefore.isEmpty else { return }
        textBefore.removeLast()
        onChange?()
    }

    func moveCursor(by offset: Int) {
        // Like UIKit, offsets count UTF-16 units.
        let whole = Array((textBefore + textAfter).utf16)
        let position = min(max(textBefore.utf16.count + offset, 0), whole.count)
        textBefore = String(decoding: whole[..<position], as: UTF16.self)
        textAfter = String(decoding: whole[position...], as: UTF16.self)
        onChange?()
    }

    func clear() {
        textBefore = ""
        textAfter = ""
        onChange?()
    }
}
