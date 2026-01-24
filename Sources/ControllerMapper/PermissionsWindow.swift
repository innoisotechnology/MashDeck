import AppKit

final class PermissionsWindowController: NSWindowController {
    private let accessibilityStatus = NSTextField(labelWithString: "")
    private let inputMonitoringStatus = NSTextField(labelWithString: "")
    private let lastCheckedStatus = NSTextField(labelWithString: "")
    private let accessibilityIndicator = StatusIndicator()
    private let inputMonitoringIndicator = StatusIndicator()
    private let onReady: () -> Void
    private let diagnosticsProvider: (() -> String)?
    private let openLogsHandler: (() -> Void)?
    private let dateFormatter: DateFormatter
    private var observers: [NSObjectProtocol] = []

    init(onReady: @escaping () -> Void, diagnosticsProvider: (() -> String)? = nil, openLogsHandler: (() -> Void)? = nil) {
        self.onReady = onReady
        self.diagnosticsProvider = diagnosticsProvider
        self.openLogsHandler = openLogsHandler
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        self.dateFormatter = formatter
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 480),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = ""
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.backgroundColor = MashDeckDesign.Colors.backgroundPrimary
        super.init(window: window)
        window.center()
        window.contentView = buildContentView()
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.verifyAndAdvance()
        })
        updateStatus()
    }

    required init?(coder: NSCoder) {
        nil
    }

    deinit {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func updateStatus() {
        let axEnabled = Permissions.accessibilityEnabled()
        let imEnabled = Permissions.inputMonitoringEnabled()

        accessibilityStatus.stringValue = axEnabled ? "Enabled" : "Not enabled"
        accessibilityStatus.textColor = axEnabled ? MashDeckDesign.Colors.success : MashDeckDesign.Colors.textSecondary
        accessibilityIndicator.status = axEnabled ? .success : .error
        accessibilityIndicator.isPulsing = !axEnabled

        inputMonitoringStatus.stringValue = imEnabled ? "Enabled" : "Not enabled"
        inputMonitoringStatus.textColor = imEnabled ? MashDeckDesign.Colors.success : MashDeckDesign.Colors.textSecondary
        inputMonitoringIndicator.status = imEnabled ? .success : .error
        inputMonitoringIndicator.isPulsing = !imEnabled

        lastCheckedStatus.stringValue = "Last checked: \(dateFormatter.string(from: Date()))"
    }

    private func buildContentView() -> NSView {
        let container = NSView()
        container.wantsLayer = true
        container.layer?.backgroundColor = MashDeckDesign.Colors.backgroundPrimary.cgColor

        // Header section with gradient accent
        let headerView = buildHeader()

        // Permission cards
        let cardsStack = NSStackView()
        cardsStack.orientation = .vertical
        cardsStack.spacing = MashDeckDesign.Spacing.md
        cardsStack.translatesAutoresizingMaskIntoConstraints = false

        cardsStack.addArrangedSubview(buildPermissionCard(
            title: "Accessibility",
            description: "Required to send keyboard shortcuts system-wide",
            statusLabel: accessibilityStatus,
            indicator: accessibilityIndicator,
            buttonTitle: "Open Settings",
            action: #selector(openAccessibility)
        ))

        cardsStack.addArrangedSubview(buildPermissionCard(
            title: "Input Monitoring",
            description: "Required to read game controller input",
            statusLabel: inputMonitoringStatus,
            indicator: inputMonitoringIndicator,
            buttonTitle: "Open Settings",
            action: #selector(openInputMonitoring)
        ))

        // Footer with action buttons
        let footerView = buildFooter()

        // Layout
        headerView.translatesAutoresizingMaskIntoConstraints = false
        footerView.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(headerView)
        container.addSubview(cardsStack)
        container.addSubview(footerView)

        NSLayoutConstraint.activate([
            headerView.topAnchor.constraint(equalTo: container.topAnchor),
            headerView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            headerView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            headerView.heightAnchor.constraint(equalToConstant: 120),

            cardsStack.topAnchor.constraint(equalTo: headerView.bottomAnchor, constant: MashDeckDesign.Spacing.xl),
            cardsStack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: MashDeckDesign.Spacing.xl),
            cardsStack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -MashDeckDesign.Spacing.xl),

            footerView.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -MashDeckDesign.Spacing.xl),
            footerView.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: MashDeckDesign.Spacing.xl),
            footerView.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -MashDeckDesign.Spacing.xl),
            footerView.heightAnchor.constraint(equalToConstant: 80)
        ])

        return container
    }

    private func buildHeader() -> NSView {
        let header = GradientHeaderView()
        header.translatesAutoresizingMaskIntoConstraints = false

        let iconLabel = NSTextField(labelWithString: "")
        iconLabel.font = NSFont.systemFont(ofSize: 42)
        iconLabel.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = NSTextField(labelWithString: "MashDeck Setup")
        titleLabel.font = MashDeckDesign.Typography.display(size: 26)
        titleLabel.textColor = MashDeckDesign.Colors.textPrimary
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let subtitleLabel = NSTextField(labelWithString: "Grant permissions to enable controller mapping")
        subtitleLabel.font = MashDeckDesign.Typography.body(size: 14)
        subtitleLabel.textColor = MashDeckDesign.Colors.textSecondary
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        header.addSubview(iconLabel)
        header.addSubview(titleLabel)
        header.addSubview(subtitleLabel)

        NSLayoutConstraint.activate([
            iconLabel.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: MashDeckDesign.Spacing.xl),
            iconLabel.centerYAnchor.constraint(equalTo: header.centerYAnchor),

            titleLabel.leadingAnchor.constraint(equalTo: iconLabel.trailingAnchor, constant: MashDeckDesign.Spacing.md),
            titleLabel.topAnchor.constraint(equalTo: header.topAnchor, constant: MashDeckDesign.Spacing.xxxl),

            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: MashDeckDesign.Spacing.xs)
        ])

        return header
    }

    private func buildPermissionCard(
        title: String,
        description: String,
        statusLabel: NSTextField,
        indicator: StatusIndicator,
        buttonTitle: String,
        action: Selector
    ) -> NSView {
        let card = CardView()
        card.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = NSTextField(labelWithString: title)
        titleLabel.font = MashDeckDesign.Typography.headline(size: 16)
        titleLabel.textColor = MashDeckDesign.Colors.textPrimary
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let descLabel = NSTextField(labelWithString: description)
        descLabel.font = MashDeckDesign.Typography.body(size: 12)
        descLabel.textColor = MashDeckDesign.Colors.textSecondary
        descLabel.translatesAutoresizingMaskIntoConstraints = false

        statusLabel.font = MashDeckDesign.Typography.mono(size: 12)
        statusLabel.translatesAutoresizingMaskIntoConstraints = false

        indicator.translatesAutoresizingMaskIntoConstraints = false

        let button = GlowButton(frame: .zero)
        button.title = buttonTitle
        button.buttonStyle = .primary
        button.target = self
        button.action = action
        button.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(titleLabel)
        card.addSubview(descLabel)
        card.addSubview(indicator)
        card.addSubview(statusLabel)
        card.addSubview(button)

        NSLayoutConstraint.activate([
            card.heightAnchor.constraint(equalToConstant: 100),

            titleLabel.topAnchor.constraint(equalTo: card.topAnchor, constant: MashDeckDesign.Spacing.lg),
            titleLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: MashDeckDesign.Spacing.lg),

            descLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: MashDeckDesign.Spacing.xs),
            descLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),

            indicator.trailingAnchor.constraint(equalTo: statusLabel.leadingAnchor, constant: -MashDeckDesign.Spacing.sm),
            indicator.centerYAnchor.constraint(equalTo: statusLabel.centerYAnchor),

            statusLabel.topAnchor.constraint(equalTo: descLabel.bottomAnchor, constant: MashDeckDesign.Spacing.md),
            statusLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),

            button.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -MashDeckDesign.Spacing.lg),
            button.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            button.widthAnchor.constraint(equalToConstant: 120),
            button.heightAnchor.constraint(equalToConstant: 32)
        ])

        return card
    }

    private func buildFooter() -> NSView {
        let footer = NSView()
        footer.translatesAutoresizingMaskIntoConstraints = false

        lastCheckedStatus.font = MashDeckDesign.Typography.caption(size: 11)
        lastCheckedStatus.textColor = MashDeckDesign.Colors.textMuted
        lastCheckedStatus.translatesAutoresizingMaskIntoConstraints = false

        let verifyButton = GlowButton(frame: .zero)
        verifyButton.title = "Verify Permissions"
        verifyButton.buttonStyle = .primary
        verifyButton.target = self
        verifyButton.action = #selector(checkAgain)
        verifyButton.translatesAutoresizingMaskIntoConstraints = false

        let resetButton = GlowButton(frame: .zero)
        resetButton.title = "Reset"
        resetButton.buttonStyle = .ghost
        resetButton.target = self
        resetButton.action = #selector(showResetHelp)
        resetButton.translatesAutoresizingMaskIntoConstraints = false

        let copyButton = GlowButton(frame: .zero)
        copyButton.title = "Copy Diagnostics"
        copyButton.buttonStyle = .ghost
        copyButton.target = self
        copyButton.action = #selector(copyDiagnostics)
        copyButton.isEnabled = diagnosticsProvider != nil
        copyButton.translatesAutoresizingMaskIntoConstraints = false

        let logsButton = GlowButton(frame: .zero)
        logsButton.title = "Logs"
        logsButton.buttonStyle = .ghost
        logsButton.target = self
        logsButton.action = #selector(openLogs)
        logsButton.isEnabled = openLogsHandler != nil
        logsButton.translatesAutoresizingMaskIntoConstraints = false

        let buttonsStack = NSStackView(views: [resetButton, copyButton, logsButton])
        buttonsStack.orientation = .horizontal
        buttonsStack.spacing = MashDeckDesign.Spacing.sm
        buttonsStack.translatesAutoresizingMaskIntoConstraints = false

        footer.addSubview(lastCheckedStatus)
        footer.addSubview(verifyButton)
        footer.addSubview(buttonsStack)

        NSLayoutConstraint.activate([
            lastCheckedStatus.topAnchor.constraint(equalTo: footer.topAnchor),
            lastCheckedStatus.leadingAnchor.constraint(equalTo: footer.leadingAnchor),

            verifyButton.topAnchor.constraint(equalTo: lastCheckedStatus.bottomAnchor, constant: MashDeckDesign.Spacing.md),
            verifyButton.leadingAnchor.constraint(equalTo: footer.leadingAnchor),
            verifyButton.widthAnchor.constraint(equalToConstant: 160),
            verifyButton.heightAnchor.constraint(equalToConstant: 36),

            buttonsStack.centerYAnchor.constraint(equalTo: verifyButton.centerYAnchor),
            buttonsStack.trailingAnchor.constraint(equalTo: footer.trailingAnchor)
        ])

        return footer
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
        verifyAndAdvance()
    }

    private func openPreferencePane(anchor: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") {
            NSWorkspace.shared.open(url)
        }
    }

    private func verifyAndAdvance() {
        updateStatus()
        if Permissions.accessibilityEnabled() && Permissions.inputMonitoringEnabled() {
            close()
            onReady()
        }
    }

    @objc private func showResetHelp() {
        let bundleId = Bundle.main.bundleIdentifier ?? "com.innoiso.mashdeck"
        let command = "tccutil reset Accessibility \(bundleId)\\n" +
                      "tccutil reset ListenEvent \(bundleId)"
        let steps = """
1) Quit MashDeck.
2) System Settings \u{2192} Privacy & Security \u{2192} Accessibility / Input Monitoring.
3) Remove MashDeck from both lists.
4) Relaunch MashDeck and re-enable permissions.
5) If it still fails, run:

\(command)
"""
        let alert = NSAlert()
        alert.messageText = "Reset Permissions"
        alert.informativeText = steps
        alert.addButton(withTitle: "Copy Reset Commands")
        alert.addButton(withTitle: "Close")
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.setString(command, forType: .string)
        }
    }

    @objc private func copyDiagnostics() {
        guard let diagnosticsProvider else { return }
        let text = diagnosticsProvider()
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    @objc private func openLogs() {
        openLogsHandler?()
    }
}

// MARK: - Gradient Header View

private final class GradientHeaderView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        wantsLayer = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let bounds = self.bounds

        // Gradient background
        let gradient = NSGradient(colors: [
            MashDeckDesign.Colors.backgroundSecondary,
            MashDeckDesign.Colors.backgroundPrimary
        ])
        gradient?.draw(in: bounds, angle: 270)

        // Accent line at bottom
        let linePath = NSBezierPath()
        linePath.move(to: NSPoint(x: 0, y: 0))
        linePath.line(to: NSPoint(x: bounds.width, y: 0))

        let lineGradient = NSGradient(colors: [
            MashDeckDesign.Colors.accentCyan.withAlphaComponent(0.0),
            MashDeckDesign.Colors.accentCyan.withAlphaComponent(0.6),
            MashDeckDesign.Colors.accentViolet.withAlphaComponent(0.6),
            MashDeckDesign.Colors.accentViolet.withAlphaComponent(0.0)
        ])
        NSGraphicsContext.saveGraphicsState()
        linePath.lineWidth = 2
        lineGradient?.draw(in: NSRect(x: 0, y: 0, width: bounds.width, height: 2), angle: 0)
        NSGraphicsContext.restoreGraphicsState()

        // Subtle grid pattern
        drawGridPattern(in: bounds)
    }

    private func drawGridPattern(in bounds: NSRect) {
        let spacing: CGFloat = 24
        NSColor.white.withAlphaComponent(0.02).setStroke()

        let path = NSBezierPath()
        path.lineWidth = 0.5

        for x in stride(from: 0, to: bounds.width, by: spacing) {
            path.move(to: NSPoint(x: x, y: 0))
            path.line(to: NSPoint(x: x, y: bounds.height))
        }
        for y in stride(from: 0, to: bounds.height, by: spacing) {
            path.move(to: NSPoint(x: 0, y: y))
            path.line(to: NSPoint(x: bounds.width, y: y))
        }
        path.stroke()
    }
}
