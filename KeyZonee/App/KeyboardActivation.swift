import Foundation

/// Whether the user has added KeyZonee in Settings.
enum KeyboardActivation {
    case enabled, disabled
    /// iOS did not provide the list of keyboards, which is normal until the user first changes it.
    case unknown

    /// iOS mirrors the list of active keyboards into every app's defaults. There is no
    /// dedicated API, so a missing list is reported as unknown instead of guessed.
    static func current(defaults: UserDefaults = .standard, extensionIdentifier: String? = extensionIdentifier) -> KeyboardActivation {
        guard let keyboards = defaults.stringArray(forKey: "AppleKeyboards"), let extensionIdentifier else { return .unknown }
        return keyboards.contains { $0 == extensionIdentifier || $0.hasPrefix(extensionIdentifier + "@") } ? .enabled : .disabled
    }

    /// Read from the embedded extension, because signing tools may change bundle identifiers.
    static let extensionIdentifier: String? = {
        guard let plugIns = Bundle.main.builtInPlugInsURL,
              let contents = try? FileManager.default.contentsOfDirectory(at: plugIns, includingPropertiesForKeys: nil) else { return nil }
        return contents.filter { $0.pathExtension == "appex" }.compactMap { Bundle(url: $0)?.bundleIdentifier }.first
    }()
}
