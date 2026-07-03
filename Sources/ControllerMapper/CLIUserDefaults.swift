import Foundation

enum CLIUserDefaults {
    static func open(domain: String) throws -> UserDefaults {
        let bundleId = Bundle.main.bundleIdentifier
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleIdentifier") as? String
        let isAppBundle = Bundle.main.bundleURL.pathExtension == "app"
        if isAppBundle, let bundleId, domain == bundleId {
            return .standard
        }
        if let defaults = UserDefaults(suiteName: domain) {
            return defaults
        }
        throw CLIUserDefaultsError("Unable to open defaults domain: \(domain)")
    }
}

struct CLIUserDefaultsError: LocalizedError, CustomStringConvertible {
    let message: String

    init(_ message: String) {
        self.message = message
    }

    var errorDescription: String? { message }
    var description: String { message }
}
