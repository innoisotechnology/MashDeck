import ApplicationServices

enum Permissions {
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
