import Foundation

/// Locates the container shared by the KeyZonee app and its keyboard.
enum AppGroup {
    static let identifier = "group.com.keyzonee.app"

    /// App Group names are unique across all developers, so whoever signs KeyZonee has to rename
    /// this one. AltStore and Scripts/sign_ipa.sh record the names they used in Info.plist.
    static func candidateIdentifiers(infoDictionary: [String: Any]?) -> [String] {
        let renamed = infoDictionary?["ALTAppGroups"] as? [String] ?? []
        return renamed.filter { $0.hasPrefix(identifier) } + renamed.filter { !$0.hasPrefix(identifier) } + [identifier]
    }

    /// `nil` when the installed build was signed without the App Group entitlement.
    static let containerURL: URL? = {
        #if canImport(Darwin)
        for candidate in candidateIdentifiers(infoDictionary: Bundle.main.infoDictionary) {
            if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: candidate) {
                return url
            }
        }
        #endif
        return nil
    }()
}
