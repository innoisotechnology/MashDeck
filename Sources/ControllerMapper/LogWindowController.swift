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
        textView.textColor = MashDeckDesign.Colors.textPrimary
        textView.backgroundColor = .clear
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 16, height: 16)
        textView.autoresizingMask = [.width, .height]
        scrollView.documentView = textView

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 800, height: 500),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "System Logs"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .visible
        // Transparent window for Liquid Glass effect
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.minSize = NSSize(width: 600, height: 300)

        // Create container with glass background
        let glassBackground = NSVisualEffectView(frame: .zero)
        glassBackground.material = .sidebar
        glassBackground.blendingMode = .behindWindow
        glassBackground.state = .active
        glassBackground.wantsLayer = true

        let header = LogHeaderView()
        header.translatesAutoresizingMaskIntoConstraints = false

        scrollView.translatesAutoresizingMaskIntoConstraints = false

        glassBackground.addSubview(header)
        glassBackground.addSubview(scrollView)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: glassBackground.topAnchor),
            header.leadingAnchor.constraint(equalTo: glassBackground.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: glassBackground.trailingAnchor),
            header.heightAnchor.constraint(equalToConstant: 48),

            scrollView.topAnchor.constraint(equalTo: header.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: glassBackground.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: glassBackground.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: glassBackground.bottomAnchor)
        ])

        window.contentView = glassBackground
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

        // Level indicator with system colors
        let levelColor: NSColor
        let levelSymbol: String
        switch entry.level {
        case .debug:
            levelColor = MashDeckDesign.Colors.textMuted
            levelSymbol = "DBG"
        case .info:
            levelColor = MashDeckDesign.Colors.info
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

// MARK: - Liquid Glass Log Header View

private final class LogHeaderView: NSVisualEffectView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupGlass()
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupGlass()
        setupViews()
    }

    private func setupGlass() {
        wantsLayer = true
        material = .headerView
        blendingMode = .withinWindow
        state = .active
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
        liveLabel.font = MashDeckDesign.Typography.rounded(size: 10, weight: .medium)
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
        super.draw(dirtyRect)
        let bounds = self.bounds

        // Subtle bottom separator
        let separatorColor = MashDeckDesign.Colors.borderSubtle
        separatorColor.setFill()
        NSRect(x: 0, y: 0, width: bounds.width, height: 0.5).fill()
    }
}
