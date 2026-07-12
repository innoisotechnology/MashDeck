import ApplicationServices
import Foundation

enum Permissions {
    static var bundleIdentifier: String {
        Bundle.main.bundleIdentifier ?? "unknown"
    }

    static var executablePath: String {
        Bundle.main.executableURL?.path ?? CommandLine.arguments.first ?? "unknown"
    }

    static var signingIdentity: String {
        Bundle.main.object(forInfoDictionaryKey: "MashDeckSigningIdentity") as? String ?? "unknown"
    }

    static var hasStableSigningIdentity: Bool {
        Bundle.main.object(forInfoDictionaryKey: "MashDeckSigningStable") as? Bool ?? false
    }

    static var currentBuildSummary: String {
        let signingMode = hasStableSigningIdentity ? "stable signature" : "ad-hoc signature"
        return "\(bundleIdentifier) • \(signingIdentity) • \(signingMode)"
    }

    static func accessibilityEnabled() -> Bool {
        AXIsProcessTrusted()
    }

    static func inputMonitoringEnabled() -> Bool {
        if #available(macOS 10.15, *) {
            return CGPreflightListenEventAccess()
        }
        return true
    }

    static func requestAccessibility() {
        let key = kAXTrustedCheckOptionPrompt.takeRetainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    static func requestInputMonitoring() {
        if #available(macOS 10.15, *) {
            CGRequestListenEventAccess()
        }
    }
}
