import Foundation

/// Speed and accuracy for one typing test.
struct TypingScore: Equatable {
    let wordsPerMinute: Int
    /// From 0 to 1.
    let accuracy: Double

    /// Uses the common definition of a word as five characters, and counts only as many
    /// characters as were typed correctly.
    init(prompt: String, typed: String, seconds: TimeInterval) {
        let expected = Array(prompt), actual = Array(typed.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !actual.isEmpty, seconds > 0 else {
            wordsPerMinute = 0
            accuracy = 0
            return
        }
        // Compare against the part of the prompt reached so far, so stopping early is fair.
        let reached = Array(expected.prefix(max(actual.count, 1)))
        let mistakes = Self.editDistance(reached, actual)
        let correct = max(0, actual.count - mistakes)
        accuracy = Double(correct) / Double(actual.count)
        wordsPerMinute = Int((Double(correct) / 5 / (seconds / 60)).rounded())
    }

    static func editDistance(_ a: [Character], _ b: [Character]) -> Int {
        guard !a.isEmpty else { return b.count }
        guard !b.isEmpty else { return a.count }
        var previous = Array(0...b.count)
        for (i, x) in a.enumerated() {
            var current = [i + 1]
            for (j, y) in b.enumerated() {
                current.append(min(previous[j + 1] + 1, current[j] + 1, previous[j] + (x == y ? 0 : 1)))
            }
            previous = current
        }
        return previous[b.count]
    }
}
