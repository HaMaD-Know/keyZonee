import Foundation

/// Somewhere small documents can be kept on this device.
protocol SettingsBackend {
    func read(_ name: String) -> Data?
    func write(_ data: Data, to name: String) throws
}

/// Stores each document as a JSON file in a directory.
struct FileBackend: SettingsBackend {
    let directory: URL

    func read(_ name: String) -> Data? {
        try? Data(contentsOf: url(name))
    }

    func write(_ data: Data, to name: String) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: url(name), options: .atomic)
    }

    private func url(_ name: String) -> URL {
        directory.appendingPathComponent(name).appendingPathExtension("json")
    }
}

final class MemoryBackend: SettingsBackend {
    struct ReadOnlyError: Error {}

    private var storage: [String: Data] = [:]
    var isReadOnly = false

    func read(_ name: String) -> Data? { storage[name] }

    func write(_ data: Data, to name: String) throws {
        if isReadOnly { throw ReadOnlyError() }
        storage[name] = data
    }
}
