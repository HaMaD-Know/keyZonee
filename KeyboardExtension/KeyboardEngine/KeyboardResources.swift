import Foundation

/// Finds the bundled data files. Replaceable so the logic can be tested outside an app bundle.
enum KeyboardResources {
    static var locate: (_ name: String, _ fileExtension: String) -> URL? = {
        Bundle.main.url(forResource: $0, withExtension: $1)
    }

    static func text(_ name: String) -> String? {
        locate(name, "tsv").flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    }
}
