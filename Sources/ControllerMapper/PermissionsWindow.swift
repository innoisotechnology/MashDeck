import AppKit

final class PermissionsWindowController: NSWindowController {
    private let accessibilityStatus = NSTextField(labelWithString: "")
    private let inputMonitoringStatus = NSTextField(labelWithString: "")
    private let onReady: () -> Void

    init(onReady: @escaping () -> Void) {
        self.onReady = onReady
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 260),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "MashDeck Setup"
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.center()
        window.contentView = buildContentView()
        updateStatus()
    }

    required init?(coder: NSCoder) {
        nil
    }

    func updateStatus() {
        let axEnabled = Permissions.accessibilityEnabled()
        let imEnabled = Permissions.inputMonitoringEnabled()
        accessibilityStatus.stringValue = statusText(label: "Accessibility", enabled: axEnabled)
        inputMonitoringStatus.stringValue = statusText(label: "Input Monitoring", enabled: imEnabled)
    }

    private func statusText(label: String, enabled: Bool) -> String {
        let state = enabled ? "Enabled" : "Not enabled"
        return "\(label): \(state)"
    }

    private func buildContentView() -> NSView {
        let container = NSStackView()
        container.orientation = .vertical
        container.spacing = 12
        container.edgeInsets = NSEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)

        let headline = NSTextField(labelWithString: "MashDeck needs permissions")
        headline.font = NSFont.systemFont(ofSize: 15, weight: .semibold)

        let blurb = NSTextField(labelWithString: "Enable these so the app can send shortcuts and read controller input system-wide.")
        blurb.lineBreakMode = .byWordWrapping
        blurb.maximumNumberOfLines = 0

        accessibilityStatus.font = NSFont.systemFont(ofSize: 13, weight: .regular)
        inputMonitoringStatus.font = NSFont.systemFont(ofSize: 13, weight: .regular)

        let accessibilityButton = NSButton(title: "Open Accessibility Settings", target: self, action: #selector(openAccessibility))
        let inputMonitoringButton = NSButton(title: "Open Input Monitoring Settings", target: self, action: #selector(openInputMonitoring))
        let checkAgainButton = NSButton(title: "Check Again", target: self, action: #selector(checkAgain))

        let buttonStack = NSStackView(views: [accessibilityButton, inputMonitoringButton, checkAgainButton])
        buttonStack.orientation = .vertical
        buttonStack.alignment = .leading
        buttonStack.spacing = 8

        container.addArrangedSubview(headline)
        container.addArrangedSubview(blurb)
        container.addArrangedSubview(accessibilityStatus)
        container.addArrangedSubview(inputMonitoringStatus)
        container.addArrangedSubview(buttonStack)

        return container
    }

    @objc private func openAccessibility() {
        Permissions.requestAccessibility()
        openPreferencePane(anchor: "Privacy_Accessibility")
    }

    @objc private func openInputMonitoring() {
        Permissions.requestInputMonitoring()
        openPreferencePane(anchor: "Privacy_ListenEvent")
    }

    @objc private func checkAgain() {
        updateStatus()
        if Permissions.accessibilityEnabled() && Permissions.inputMonitoringEnabled() {
            close()
            onReady()
        }
    }

    private func openPreferencePane(anchor: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") {
            NSWorkspace.shared.open(url)
        }
    }
}
