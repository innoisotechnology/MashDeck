import AppKit

// MARK: - MashDeck Design System
// A bold, gaming-inspired aesthetic with neon accents and dark themes

enum MashDeckDesign {

    // MARK: - Color Palette
    enum Colors {
        // Base colors - deep dark theme
        static let backgroundDeep = NSColor(hex: "#0A0A0F")!
        static let backgroundPrimary = NSColor(hex: "#12121A")!
        static let backgroundSecondary = NSColor(hex: "#1A1A24")!
        static let backgroundTertiary = NSColor(hex: "#222230")!
        static let backgroundElevated = NSColor(hex: "#2A2A3A")!

        // Glass effect backgrounds
        static let glassLight = NSColor(white: 1.0, alpha: 0.05)
        static let glassMedium = NSColor(white: 1.0, alpha: 0.08)
        static let glassHeavy = NSColor(white: 1.0, alpha: 0.12)

        // Accent colors - electric neon
        static let accentCyan = NSColor(hex: "#00E5FF")!
        static let accentViolet = NSColor(hex: "#7B2FFF")!
        static let accentMagenta = NSColor(hex: "#FF00FF")!
        static let accentPink = NSColor(hex: "#FF2D95")!
        static let accentOrange = NSColor(hex: "#FF6B35")!

        // Semantic colors
        static let success = NSColor(hex: "#00FF88")!
        static let warning = NSColor(hex: "#FFB800")!
        static let error = NSColor(hex: "#FF3366")!
        static let info = NSColor(hex: "#00BFFF")!

        // Text colors
        static let textPrimary = NSColor(white: 0.95, alpha: 1.0)
        static let textSecondary = NSColor(white: 0.65, alpha: 1.0)
        static let textMuted = NSColor(white: 0.45, alpha: 1.0)
        static let textAccent = accentCyan

        // Border colors
        static let borderSubtle = NSColor(white: 1.0, alpha: 0.08)
        static let borderMedium = NSColor(white: 1.0, alpha: 0.15)
        static let borderAccent = accentCyan.withAlphaComponent(0.4)

        // Gradient colors for radial menu
        static let radialSlotColors: [NSColor] = [
            NSColor(hex: "#00E5FF")!,  // Cyan
            NSColor(hex: "#00BFFF")!,  // Sky
            NSColor(hex: "#7B2FFF")!,  // Violet
            NSColor(hex: "#9D4EDD")!,  // Purple
            NSColor(hex: "#FF2D95")!,  // Pink
            NSColor(hex: "#FF6B35")!,  // Orange
            NSColor(hex: "#00FF88")!,  // Green
            NSColor(hex: "#FFB800")!   // Gold
        ]
    }

    // MARK: - Typography
    enum Typography {
        // Display - for window titles and hero text
        static func display(size: CGFloat = 24) -> NSFont {
            NSFont.systemFont(ofSize: size, weight: .bold)
        }

        // Headline - for section headers
        static func headline(size: CGFloat = 18) -> NSFont {
            NSFont.systemFont(ofSize: size, weight: .semibold)
        }

        // Title - for card titles
        static func title(size: CGFloat = 15) -> NSFont {
            NSFont.systemFont(ofSize: size, weight: .medium)
        }

        // Body - for regular content
        static func body(size: CGFloat = 13) -> NSFont {
            NSFont.systemFont(ofSize: size, weight: .regular)
        }

        // Caption - for labels and helper text
        static func caption(size: CGFloat = 11) -> NSFont {
            NSFont.systemFont(ofSize: size, weight: .regular)
        }

        // Mono - for technical content like keys, commands
        static func mono(size: CGFloat = 13) -> NSFont {
            NSFont.monospacedSystemFont(ofSize: size, weight: .medium)
        }

        // Mono bold - for emphasized technical content
        static func monoBold(size: CGFloat = 13) -> NSFont {
            NSFont.monospacedSystemFont(ofSize: size, weight: .bold)
        }

        // Icon font - for emoji/icons
        static func icon(size: CGFloat = 20) -> NSFont {
            NSFont.systemFont(ofSize: size, weight: .regular)
        }
    }

    // MARK: - Spacing
    enum Spacing {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
        static let xxxl: CGFloat = 48
    }

    // MARK: - Corner Radius
    enum Radius {
        static let sm: CGFloat = 6
        static let md: CGFloat = 10
        static let lg: CGFloat = 16
        static let xl: CGFloat = 24
        static let full: CGFloat = 9999
    }

    // MARK: - Shadows
    enum Shadows {
        static func glow(color: NSColor, radius: CGFloat = 12) -> NSShadow {
            let shadow = NSShadow()
            shadow.shadowColor = color.withAlphaComponent(0.5)
            shadow.shadowBlurRadius = radius
            shadow.shadowOffset = .zero
            return shadow
        }

        static var subtle: NSShadow {
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
            shadow.shadowBlurRadius = 8
            shadow.shadowOffset = NSSize(width: 0, height: -2)
            return shadow
        }

        static var elevated: NSShadow {
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.5)
            shadow.shadowBlurRadius = 20
            shadow.shadowOffset = NSSize(width: 0, height: -4)
            return shadow
        }
    }

    // MARK: - Animation Durations
    enum Animation {
        static let fast: TimeInterval = 0.15
        static let normal: TimeInterval = 0.25
        static let slow: TimeInterval = 0.4
        static let verySlow: TimeInterval = 0.6
    }
}

// MARK: - Styled Components

/// A glass-effect panel view with optional glow
final class GlassPanel: NSView {
    var cornerRadius: CGFloat = MashDeckDesign.Radius.lg {
        didSet { needsDisplay = true }
    }

    var glowColor: NSColor? {
        didSet { needsDisplay = true }
    }

    var borderColor: NSColor = MashDeckDesign.Colors.borderSubtle {
        didSet { needsDisplay = true }
    }

    var backgroundColor: NSColor = MashDeckDesign.Colors.backgroundSecondary {
        didSet { needsDisplay = true }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        wantsLayer = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let bounds = self.bounds.insetBy(dx: 2, dy: 2)
        let path = NSBezierPath(roundedRect: bounds, xRadius: cornerRadius, yRadius: cornerRadius)

        // Glow effect
        if let glow = glowColor {
            NSGraphicsContext.saveGraphicsState()
            let shadow = MashDeckDesign.Shadows.glow(color: glow, radius: 16)
            shadow.set()
            glow.withAlphaComponent(0.3).setFill()
            path.fill()
            NSGraphicsContext.restoreGraphicsState()
        }

        // Background fill
        backgroundColor.setFill()
        path.fill()

        // Glass overlay gradient
        let gradient = NSGradient(colors: [
            NSColor.white.withAlphaComponent(0.08),
            NSColor.white.withAlphaComponent(0.02)
        ])
        gradient?.draw(in: path, angle: 90)

        // Border
        borderColor.setStroke()
        path.lineWidth = 1
        path.stroke()
    }
}

/// A styled text field with neon accent
final class StyledTextField: NSTextField {
    var accentColor: NSColor = MashDeckDesign.Colors.accentCyan {
        didSet { updateAppearance() }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupStyle()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupStyle()
    }

    private func setupStyle() {
        wantsLayer = true
        layer?.cornerRadius = MashDeckDesign.Radius.sm
        layer?.borderWidth = 1
        layer?.borderColor = MashDeckDesign.Colors.borderMedium.cgColor
        layer?.backgroundColor = MashDeckDesign.Colors.backgroundTertiary.cgColor

        font = MashDeckDesign.Typography.mono()
        textColor = MashDeckDesign.Colors.textPrimary
        backgroundColor = .clear
        isBordered = false
        focusRingType = .none

        cell?.lineBreakMode = .byTruncatingTail
    }

    private func updateAppearance() {
        layer?.borderColor = accentColor.withAlphaComponent(0.4).cgColor
    }

    override func becomeFirstResponder() -> Bool {
        let result = super.becomeFirstResponder()
        if result {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = MashDeckDesign.Animation.fast
                layer?.borderColor = accentColor.cgColor
                layer?.borderWidth = 2
            }
        }
        return result
    }

    override func resignFirstResponder() -> Bool {
        let result = super.resignFirstResponder()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = MashDeckDesign.Animation.fast
            layer?.borderColor = MashDeckDesign.Colors.borderMedium.cgColor
            layer?.borderWidth = 1
        }
        return result
    }
}

/// A styled button with gradient and glow
final class GlowButton: NSButton {
    enum Style {
        case primary
        case secondary
        case ghost
        case danger
    }

    var buttonStyle: Style = .primary {
        didSet { needsDisplay = true }
    }

    private var isHovered = false
    private var trackingArea: NSTrackingArea?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupButton()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupButton()
    }

    private func setupButton() {
        wantsLayer = true
        layer?.cornerRadius = MashDeckDesign.Radius.sm
        isBordered = false
        bezelStyle = .regularSquare
        font = MashDeckDesign.Typography.title(size: 13)

        updateTrackingArea()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        updateTrackingArea()
    }

    private func updateTrackingArea() {
        if let existing = trackingArea {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let bounds = self.bounds
        let path = NSBezierPath(roundedRect: bounds, xRadius: MashDeckDesign.Radius.sm, yRadius: MashDeckDesign.Radius.sm)

        let colors: (bg: NSColor, border: NSColor, text: NSColor, glow: NSColor?)
        switch buttonStyle {
        case .primary:
            colors = (
                MashDeckDesign.Colors.accentCyan.withAlphaComponent(isHovered ? 0.25 : 0.15),
                MashDeckDesign.Colors.accentCyan.withAlphaComponent(isHovered ? 0.8 : 0.5),
                MashDeckDesign.Colors.accentCyan,
                isHovered ? MashDeckDesign.Colors.accentCyan : nil
            )
        case .secondary:
            colors = (
                MashDeckDesign.Colors.backgroundTertiary,
                MashDeckDesign.Colors.borderMedium,
                MashDeckDesign.Colors.textPrimary,
                nil
            )
        case .ghost:
            colors = (
                isHovered ? MashDeckDesign.Colors.glassLight : .clear,
                .clear,
                MashDeckDesign.Colors.textSecondary,
                nil
            )
        case .danger:
            colors = (
                MashDeckDesign.Colors.error.withAlphaComponent(isHovered ? 0.25 : 0.15),
                MashDeckDesign.Colors.error.withAlphaComponent(isHovered ? 0.8 : 0.5),
                MashDeckDesign.Colors.error,
                isHovered ? MashDeckDesign.Colors.error : nil
            )
        }

        // Glow effect
        if let glow = colors.glow {
            NSGraphicsContext.saveGraphicsState()
            let shadow = MashDeckDesign.Shadows.glow(color: glow, radius: 8)
            shadow.set()
            glow.withAlphaComponent(0.3).setFill()
            path.fill()
            NSGraphicsContext.restoreGraphicsState()
        }

        // Background
        colors.bg.setFill()
        path.fill()

        // Border
        if colors.border != .clear {
            colors.border.setStroke()
            path.lineWidth = 1
            path.stroke()
        }

        // Text
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font ?? MashDeckDesign.Typography.title(size: 13),
            .foregroundColor: isEnabled ? colors.text : colors.text.withAlphaComponent(0.4),
            .paragraphStyle: paragraph
        ]
        let textRect = bounds.insetBy(dx: 8, dy: 4)
        title.draw(in: textRect, withAttributes: attributes)
    }
}

/// A styled section header with accent line
final class SectionHeader: NSView {
    var title: String = "" {
        didSet { needsDisplay = true }
    }

    var accentColor: NSColor = MashDeckDesign.Colors.accentCyan {
        didSet { needsDisplay = true }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    convenience init(title: String) {
        self.init(frame: .zero)
        self.title = title
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: 32)
    }

    override func draw(_ dirtyRect: NSRect) {
        let bounds = self.bounds

        // Accent line
        let lineRect = NSRect(x: 0, y: bounds.midY - 1, width: 4, height: 18)
        let linePath = NSBezierPath(roundedRect: lineRect, xRadius: 2, yRadius: 2)
        accentColor.setFill()
        linePath.fill()

        // Title
        let attributes: [NSAttributedString.Key: Any] = [
            .font: MashDeckDesign.Typography.headline(size: 16),
            .foregroundColor: MashDeckDesign.Colors.textPrimary
        ]
        let textRect = NSRect(x: 12, y: bounds.midY - 10, width: bounds.width - 16, height: 24)
        title.draw(in: textRect, withAttributes: attributes)
    }
}

/// A control row container with label
final class ControlRow: NSView {
    private let labelView: NSTextField
    private let contentStack: NSStackView

    var label: String {
        get { labelView.stringValue }
        set { labelView.stringValue = newValue }
    }

    override init(frame frameRect: NSRect) {
        labelView = NSTextField(labelWithString: "")
        contentStack = NSStackView()
        super.init(frame: frameRect)
        setupView()
    }

    required init?(coder: NSCoder) {
        labelView = NSTextField(labelWithString: "")
        contentStack = NSStackView()
        super.init(coder: coder)
        setupView()
    }

    convenience init(label: String) {
        self.init(frame: .zero)
        self.label = label
    }

    private func setupView() {
        labelView.font = MashDeckDesign.Typography.title(size: 14)
        labelView.textColor = MashDeckDesign.Colors.textPrimary
        labelView.translatesAutoresizingMaskIntoConstraints = false
        labelView.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        labelView.widthAnchor.constraint(equalToConstant: 140).isActive = true

        contentStack.orientation = .horizontal
        contentStack.spacing = MashDeckDesign.Spacing.sm
        contentStack.alignment = .centerY
        contentStack.translatesAutoresizingMaskIntoConstraints = false

        let mainStack = NSStackView(views: [labelView, contentStack])
        mainStack.orientation = .horizontal
        mainStack.spacing = MashDeckDesign.Spacing.md
        mainStack.alignment = .centerY
        mainStack.translatesAutoresizingMaskIntoConstraints = false

        addSubview(mainStack)
        NSLayoutConstraint.activate([
            mainStack.topAnchor.constraint(equalTo: topAnchor),
            mainStack.leadingAnchor.constraint(equalTo: leadingAnchor),
            mainStack.trailingAnchor.constraint(equalTo: trailingAnchor),
            mainStack.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    func addContent(_ view: NSView) {
        contentStack.addArrangedSubview(view)
    }

    func setContent(_ views: [NSView]) {
        contentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        views.forEach { contentStack.addArrangedSubview($0) }
    }
}

/// A card container with styled background
final class CardView: NSView {
    var cornerRadius: CGFloat = MashDeckDesign.Radius.md {
        didSet { needsDisplay = true }
    }

    var isSelected: Bool = false {
        didSet { needsDisplay = true }
    }

    var accentColor: NSColor = MashDeckDesign.Colors.accentCyan {
        didSet { needsDisplay = true }
    }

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
        let path = NSBezierPath(roundedRect: bounds, xRadius: cornerRadius, yRadius: cornerRadius)

        // Background
        MashDeckDesign.Colors.backgroundSecondary.setFill()
        path.fill()

        // Glass overlay
        let gradient = NSGradient(colors: [
            NSColor.white.withAlphaComponent(0.04),
            NSColor.white.withAlphaComponent(0.01)
        ])
        gradient?.draw(in: path, angle: 90)

        // Border
        let borderColor = isSelected ? accentColor : MashDeckDesign.Colors.borderSubtle
        borderColor.setStroke()
        path.lineWidth = isSelected ? 2 : 1
        path.stroke()

        // Selected glow
        if isSelected {
            NSGraphicsContext.saveGraphicsState()
            let glowPath = NSBezierPath(roundedRect: bounds.insetBy(dx: -4, dy: -4), xRadius: cornerRadius + 4, yRadius: cornerRadius + 4)
            accentColor.withAlphaComponent(0.2).setFill()
            glowPath.fill()
            NSGraphicsContext.restoreGraphicsState()
        }
    }
}

/// A status indicator dot with pulse animation
final class StatusIndicator: NSView {
    enum Status {
        case success, warning, error, info, inactive

        var color: NSColor {
            switch self {
            case .success: return MashDeckDesign.Colors.success
            case .warning: return MashDeckDesign.Colors.warning
            case .error: return MashDeckDesign.Colors.error
            case .info: return MashDeckDesign.Colors.info
            case .inactive: return MashDeckDesign.Colors.textMuted
            }
        }
    }

    var status: Status = .inactive {
        didSet {
            needsDisplay = true
            updatePulse()
        }
    }

    var isPulsing: Bool = false {
        didSet { updatePulse() }
    }

    private var pulseLayer: CAShapeLayer?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        wantsLayer = true
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: 12, height: 12)
    }

    override func draw(_ dirtyRect: NSRect) {
        let bounds = self.bounds
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let radius: CGFloat = 4

        // Outer glow
        let glowPath = NSBezierPath(ovalIn: CGRect(x: center.x - radius - 2, y: center.y - radius - 2, width: (radius + 2) * 2, height: (radius + 2) * 2))
        status.color.withAlphaComponent(0.3).setFill()
        glowPath.fill()

        // Core dot
        let corePath = NSBezierPath(ovalIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        status.color.setFill()
        corePath.fill()
    }

    private func updatePulse() {
        pulseLayer?.removeFromSuperlayer()
        guard isPulsing && status != .inactive else { return }

        let pulse = CAShapeLayer()
        pulse.bounds = CGRect(x: 0, y: 0, width: 24, height: 24)
        pulse.position = CGPoint(x: bounds.midX, y: bounds.midY)
        pulse.path = CGPath(ellipseIn: pulse.bounds, transform: nil)
        pulse.fillColor = status.color.withAlphaComponent(0.4).cgColor

        let scaleAnim = CABasicAnimation(keyPath: "transform.scale")
        scaleAnim.fromValue = 0.5
        scaleAnim.toValue = 1.5

        let opacityAnim = CABasicAnimation(keyPath: "opacity")
        opacityAnim.fromValue = 0.6
        opacityAnim.toValue = 0.0

        let group = CAAnimationGroup()
        group.animations = [scaleAnim, opacityAnim]
        group.duration = 1.5
        group.repeatCount = .infinity

        pulse.add(group, forKey: "pulse")
        layer?.insertSublayer(pulse, at: 0)
        pulseLayer = pulse
    }
}

// MARK: - Helper Extensions

extension NSView {
    func addGlassBackground(cornerRadius: CGFloat = MashDeckDesign.Radius.md) {
        wantsLayer = true
        layer?.cornerRadius = cornerRadius
        layer?.backgroundColor = MashDeckDesign.Colors.backgroundSecondary.cgColor
        layer?.borderWidth = 1
        layer?.borderColor = MashDeckDesign.Colors.borderSubtle.cgColor
    }
}

extension NSStackView {
    static func styled(
        orientation: NSUserInterfaceLayoutOrientation = .vertical,
        spacing: CGFloat = MashDeckDesign.Spacing.md,
        alignment: NSLayoutConstraint.Attribute = .leading
    ) -> NSStackView {
        let stack = NSStackView()
        stack.orientation = orientation
        stack.spacing = spacing
        stack.alignment = alignment
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }
}
