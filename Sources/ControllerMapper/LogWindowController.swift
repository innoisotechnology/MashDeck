import AppKit

final class LogWindowController: NSWindowController {
    private let textView = NSTextView()
    private var observerId: UUID?

    init() {
        let scrollView = NSScrollView(frame: .zero)
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = false
        scrollView.scrollerStyle = .overlay
        scrollView.drawsBackground = false
        scrollView.backgroundColor = .clear

        textView.isEditable = false
        textView.isSelectable = true
        textView.font = MashDeckDesign.Typography.mono(size: 12)
        textView.textColor = MashDeckDesign.Colors.success
        textView.backgroundColor = MashDeckDesign.Colors.backgroundDeep
        textView.textContainerInset = NSSize(width: 16, height: 16)
        textView.autoresizingMask = [.width, .height]
        textView.drawsBackground = true
        scrollView.documentView = textView

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 800, height: 500),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = ""
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.backgroundColor = MashDeckDesign.Colors.backgroundDeep
        window.minSize = NSSize(width: 600, height: 300)

        // Create container with header
        let container = NSView()
        container.wantsLayer = true
        container.layer?.backgroundColor = MashDeckDesign.Colors.backgroundDeep.cgColor

        let header = LogHeaderView()
        header.translatesAutoresizingMaskIntoConstraints = false

        scrollView.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(header)
        container.addSubview(scrollView)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: container.topAnchor),
            header.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            header.heightAnchor.constraint(equalToConstant: 52),

            scrollView.topAnchor.constraint(equalTo: header.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        window.contentView = container
        window.center()

        super.init(window: window)

        loadSnapshot()
        observerId = AppLog.shared.addObserver { [weak self] entry in
            DispatchQueue.main.async {
                self?.append(entry: entry)
            }
        }
    }

    required init?(coder: NSCoder) {
        return nil
    }

    deinit {
        if let id = observerId {
            AppLog.shared.removeObserver(id)
        }
    }

    private func loadSnapshot() {
        let entries = AppLog.shared.snapshot()
        let attributedString = NSMutableAttributedString()

        for entry in entries {
            attributedString.append(formatEntry(entry))
            attributedString.append(NSAttributedString(string: "\n"))
        }

        textView.textStorage?.setAttributedString(attributedString)
        scrollToBottom()
    }

    private func append(entry: AppLog.Entry) {
        let attributedLine = formatEntry(entry)
        let newLine = NSMutableAttributedString(attributedString: attributedLine)
        newLine.append(NSAttributedString(string: "\n"))

        if textView.textStorage?.length == 0 {
            textView.textStorage?.setAttributedString(newLine)
        } else {
            textView.textStorage?.append(newLine)
        }
        scrollToBottom()
    }

    private func formatEntry(_ entry: AppLog.Entry) -> NSAttributedString {
        let result = NSMutableAttributedString()

        // Timestamp
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        let timestamp = formatter.string(from: entry.timestamp)

        let timestampAttrs: [NSAttributedString.Key: Any] = [
            .font: MashDeckDesign.Typography.mono(size: 11),
            .foregroundColor: MashDeckDesign.Colors.textMuted
        ]
        result.append(NSAttributedString(string: "[\(timestamp)] ", attributes: timestampAttrs))

        // Level indicator
        let levelColor: NSColor
        let levelSymbol: String
        switch entry.level {
        case .debug:
            levelColor = MashDeckDesign.Colors.textMuted
            levelSymbol = "DBG"
        case .info:
            levelColor = MashDeckDesign.Colors.accentCyan
            levelSymbol = "INF"
        case .warning:
            levelColor = MashDeckDesign.Colors.warning
            levelSymbol = "WRN"
        case .error:
            levelColor = MashDeckDesign.Colors.error
            levelSymbol = "ERR"
        }

        let levelAttrs: [NSAttributedString.Key: Any] = [
            .font: MashDeckDesign.Typography.monoBold(size: 11),
            .foregroundColor: levelColor
        ]
        result.append(NSAttributedString(string: "\(levelSymbol) ", attributes: levelAttrs))

        // Message
        let messageAttrs: [NSAttributedString.Key: Any] = [
            .font: MashDeckDesign.Typography.mono(size: 12),
            .foregroundColor: MashDeckDesign.Colors.textPrimary
        ]
        result.append(NSAttributedString(string: entry.message, attributes: messageAttrs))

        return result
    }

    private func scrollToBottom() {
        let range = NSRange(location: textView.string.count, length: 0)
        textView.scrollRangeToVisible(range)
    }
}

// MARK: - Log Header View

private final class LogHeaderView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        wantsLayer = true
        setupViews()
    }

    private func setupViews() {
        let titleLabel = NSTextField(labelWithString: "System Logs")
        titleLabel.font = MashDeckDesign.Typography.headline(size: 14)
        titleLabel.textColor = MashDeckDesign.Colors.textPrimary
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let indicator = StatusIndicator()
        indicator.status = .success
        indicator.isPulsing = true
        indicator.translatesAutoresizingMaskIntoConstraints = false

        let liveLabel = NSTextField(labelWithString: "LIVE")
        liveLabel.font = MashDeckDesign.Typography.mono(size: 10)
        liveLabel.textColor = MashDeckDesign.Colors.success
        liveLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(titleLabel)
        addSubview(indicator)
        addSubview(liveLabel)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MashDeckDesign.Spacing.lg),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),

            indicator.trailingAnchor.constraint(equalTo: liveLabel.leadingAnchor, constant: -MashDeckDesign.Spacing.xs),
            indicator.centerYAnchor.constraint(equalTo: centerYAnchor),

            liveLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -MashDeckDesign.Spacing.lg),
            liveLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    override func draw(_ dirtyRect: NSRect) {
        let bounds = self.bounds

        // Background
        MashDeckDesign.Colors.backgroundSecondary.setFill()
        bounds.fill()

        // Bottom border with gradient
        let lineGradient = NSGradient(colors: [
            MashDeckDesign.Colors.accentCyan.withAlphaComponent(0.0),
            MashDeckDesign.Colors.accentCyan.withAlphaComponent(0.4),
            MashDeckDesign.Colors.accentCyan.withAlphaComponent(0.4),
            MashDeckDesign.Colors.accentCyan.withAlphaComponent(0.0)
        ])
        lineGradient?.draw(in: NSRect(x: 0, y: 0, width: bounds.width, height: 1), angle: 0)
    }
}
