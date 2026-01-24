import AppKit

// MARK: - MashDeck Design System
// Aligned with Apple's Liquid Glass design principles
// Uses system materials, colors, and standard components that automatically
// adopt Liquid Glass appearance on macOS Tahoe and later.

enum MashDeckDesign {

    // MARK: - Color Palette
    // Use semantic system colors that adapt to Liquid Glass materials
    enum Colors {
        // System semantic colors - these adapt automatically
        static var backgroundPrimary: NSColor { .windowBackgroundColor }
        static var backgroundSecondary: NSColor { .controlBackgroundColor }
        static var backgroundTertiary: NSColor { .underPageBackgroundColor }

        // For custom glass-like overlays (use sparingly)
        static var glassRegular: NSColor { .quaternaryLabelColor }
        static var glassClear: NSColor { .separatorColor }
        static var glassThick: NSColor { .tertiaryLabelColor }

        // System accent - respects user preference
        static var accent: NSColor { .controlAccentColor }

        // Semantic colors - use system variants
        static var success: NSColor { .systemGreen }
        static var warning: NSColor { .systemOrange }
        static var error: NSColor { .systemRed }
        static var info: NSColor { .systemBlue }

        // Text colors - system semantic
        static var textPrimary: NSColor { .labelColor }
        static var textSecondary: NSColor { .secondaryLabelColor }
        static var textMuted: NSColor { .tertiaryLabelColor }
        static var textAccent: NSColor { .controlAccentColor }

        // Border colors
        static var borderSubtle: NSColor { .separatorColor }
        static var borderMedium: NSColor { .tertiaryLabelColor }
        static var borderAccent: NSColor { .controlAccentColor }

        // Radial menu colors - softer system palette
        static let radialSlotColors: [NSColor] = [
            .systemBlue,
            .systemCyan,
            .systemTeal,
            .systemMint,
            .systemGreen,
            .systemYellow,
            .systemOrange,
            .systemPink
        ]

        // Legacy compatibility aliases
        static var backgroundDeep: NSColor { backgroundPrimary }
        static var backgroundElevated: NSColor { backgroundTertiary }
        static var accentCyan: NSColor { .systemCyan }
        static var accentViolet: NSColor { .systemPurple }
        static var accentMagenta: NSColor { .systemPink }
        static var accentPink: NSColor { .systemPink }
        static var accentOrange: NSColor { .systemOrange }
        static var glassLight: NSColor { glassClear }
        static var glassMedium: NSColor { glassRegular }
        static var glassHeavy: NSColor { glassThick }
    }

    // MARK: - Typography
    // Use system fonts that adapt to user preferences
    enum Typography {
        static func display(size: CGFloat = 28) -> NSFont {
            .systemFont(ofSize: size, weight: .bold)
        }

        static func headline(size: CGFloat = 17) -> NSFont {
            .systemFont(ofSize: size, weight: .semibold)
        }

        static func title(size: CGFloat = 15) -> NSFont {
            .systemFont(ofSize: size, weight: .medium)
        }

        static func body(size: CGFloat = 13) -> NSFont {
            .systemFont(ofSize: size, weight: .regular)
        }

        static func caption(size: CGFloat = 11) -> NSFont {
            .systemFont(ofSize: size, weight: .regular)
        }

        static func mono(size: CGFloat = 13) -> NSFont {
            .monospacedSystemFont(ofSize: size, weight: .medium)
        }

        static func monoBold(size: CGFloat = 13) -> NSFont {
            .monospacedSystemFont(ofSize: size, weight: .semibold)
        }

        static func rounded(size: CGFloat = 13, weight: NSFont.Weight = .medium) -> NSFont {
            let font = NSFont.systemFont(ofSize: size, weight: weight)
            if let descriptor = font.fontDescriptor.withDesign(.rounded) {
                return NSFont(descriptor: descriptor, size: size) ?? font
            }
            return font
        }

        static func icon(size: CGFloat = 20) -> NSFont {
            .systemFont(ofSize: size, weight: .regular)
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
    // Liquid Glass uses larger, continuous corner radii
    enum Radius {
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 20
        static let xl: CGFloat = 28
        static let capsule: CGFloat = 9999
    }

    // MARK: - Shadows
    // Subtle, diffuse shadows for depth
    enum Shadows {
        static func subtle() -> NSShadow {
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.shadowColor.withAlphaComponent(0.15)
            shadow.shadowBlurRadius = 8
            shadow.shadowOffset = NSSize(width: 0, height: -2)
            return shadow
        }

        static func elevated() -> NSShadow {
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.shadowColor.withAlphaComponent(0.25)
            shadow.shadowBlurRadius = 16
            shadow.shadowOffset = NSSize(width: 0, height: -4)
            return shadow
        }

        // Legacy compatibility
        static func glow(color: NSColor, radius: CGFloat = 12) -> NSShadow {
            subtle()
        }
    }

    // MARK: - Animation
    enum Animation {
        static let fast: TimeInterval = 0.15
        static let normal: TimeInterval = 0.25
        static let slow: TimeInterval = 0.4
        static let spring: TimeInterval = 0.5
    }
}

// MARK: - Glass Panel
// Uses NSVisualEffectView for translucent blur effect

final class GlassPanel: NSVisualEffectView {
    var cornerRadius: CGFloat = MashDeckDesign.Radius.lg {
        didSet {
            layer?.cornerRadius = cornerRadius
            layer?.cornerCurve = .continuous
        }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        wantsLayer = true
        // Lighter material for more see-through glass
        material = .popover
        blendingMode = .behindWindow
        state = .active
        layer?.cornerRadius = cornerRadius
        layer?.cornerCurve = .continuous
        // Subtle specular border
        layer?.borderWidth = 0.5
        layer?.borderColor = NSColor.white.withAlphaComponent(0.2).cgColor
    }

    // Legacy compatibility
    var glowColor: NSColor? {
        get { nil }
        set { }
    }

    var borderColor: NSColor = .separatorColor
    var backgroundColor: NSColor = .clear
}

// MARK: - Styled Text Field

final class StyledTextField: NSTextField {
    var accentColor: NSColor = .controlAccentColor

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        wantsLayer = true
        layer?.cornerRadius = MashDeckDesign.Radius.sm
        layer?.cornerCurve = .continuous

        font = MashDeckDesign.Typography.mono()
        textColor = .labelColor
        backgroundColor = .textBackgroundColor
        isBordered = true
        bezelStyle = .roundedBezel
        focusRingType = .default

        cell?.lineBreakMode = .byTruncatingTail
    }
}

// MARK: - Glass Button
// Styled buttons with glass-like appearance

final class GlowButton: NSButton {
    enum Style {
        case primary
        case secondary
        case ghost
        case danger
    }

    var buttonStyle: Style = .primary {
        didSet { updateAppearance() }
    }

    private var trackingArea: NSTrackingArea?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        wantsLayer = true
        layer?.cornerRadius = MashDeckDesign.Radius.md
        layer?.cornerCurve = .continuous
        bezelStyle = .rounded
        isBordered = true
        font = MashDeckDesign.Typography.title(size: 13)
        updateAppearance()
    }

    private func updateAppearance() {
        switch buttonStyle {
        case .primary:
            bezelColor = .controlAccentColor
            contentTintColor = .white
        case .secondary:
            bezelColor = nil
            contentTintColor = .labelColor
            layer?.backgroundColor = NSColor.white.withAlphaComponent(0.08).cgColor
            layer?.borderWidth = 0.5
            layer?.borderColor = NSColor.white.withAlphaComponent(0.15).cgColor
        case .ghost:
            isBordered = false
            contentTintColor = .secondaryLabelColor
            layer?.backgroundColor = .clear
        case .danger:
            bezelColor = .systemRed
            contentTintColor = .white
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingArea {
            removeTrackingArea(existing)
        }
        trackingArea = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInActiveApp],
            owner: self,
            userInfo: nil
        )
        if let area = trackingArea {
            addTrackingArea(area)
        }
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            if buttonStyle == .secondary || buttonStyle == .ghost {
                animator().layer?.backgroundColor = NSColor.white.withAlphaComponent(0.12).cgColor
            }
        }
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            updateAppearance()
        }
    }
}

// MARK: - Section Header

final class SectionHeader: NSView {
    var title: String = "" {
        didSet { titleLabel.stringValue = title }
    }

    var accentColor: NSColor = .controlAccentColor {
        didSet { accentView.layer?.backgroundColor = accentColor.cgColor }
    }

    private let accentView = NSView()
    private let titleLabel = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    convenience init(title: String) {
        self.init(frame: .zero)
        self.title = title
        titleLabel.stringValue = title
    }

    private func setup() {
        accentView.wantsLayer = true
        accentView.layer?.backgroundColor = accentColor.cgColor
        accentView.layer?.cornerRadius = 2
        accentView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = MashDeckDesign.Typography.headline(size: 15)
        titleLabel.textColor = .labelColor
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(accentView)
        addSubview(titleLabel)

        NSLayoutConstraint.activate([
            accentView.leadingAnchor.constraint(equalTo: leadingAnchor),
            accentView.centerYAnchor.constraint(equalTo: centerYAnchor),
            accentView.widthAnchor.constraint(equalToConstant: 4),
            accentView.heightAnchor.constraint(equalToConstant: 16),

            titleLabel.leadingAnchor.constraint(equalTo: accentView.trailingAnchor, constant: 8),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: 32)
    }
}

// MARK: - Control Row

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
        setup()
    }

    required init?(coder: NSCoder) {
        labelView = NSTextField(labelWithString: "")
        contentStack = NSStackView()
        super.init(coder: coder)
        setup()
    }

    convenience init(label: String) {
        self.init(frame: .zero)
        self.label = label
    }

    private func setup() {
        labelView.font = MashDeckDesign.Typography.body()
        labelView.textColor = .secondaryLabelColor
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

// MARK: - Card View
// Uses NSVisualEffectView for translucent glass material

final class CardView: NSVisualEffectView {
    var cornerRadius: CGFloat = MashDeckDesign.Radius.lg {
        didSet {
            layer?.cornerRadius = cornerRadius
            layer?.cornerCurve = .continuous
        }
    }

    var isSelected: Bool = false {
        didSet { updateSelection() }
    }

    var accentColor: NSColor = .controlAccentColor

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        wantsLayer = true
        // Use a lighter material for more translucency
        material = .hudWindow
        blendingMode = .withinWindow
        state = .active
        layer?.cornerRadius = cornerRadius
        layer?.cornerCurve = .continuous
        layer?.borderWidth = 0.5
        layer?.borderColor = NSColor.white.withAlphaComponent(0.15).cgColor
    }

    private func updateSelection() {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = MashDeckDesign.Animation.fast
            layer?.borderColor = isSelected ? accentColor.withAlphaComponent(0.6).cgColor : NSColor.white.withAlphaComponent(0.15).cgColor
            layer?.borderWidth = isSelected ? 1.5 : 0.5
        }
    }
}

// MARK: - Status Indicator

final class StatusIndicator: NSView {
    enum Status {
        case success, warning, error, info, inactive

        var color: NSColor {
            switch self {
            case .success: return .systemGreen
            case .warning: return .systemOrange
            case .error: return .systemRed
            case .info: return .systemBlue
            case .inactive: return .tertiaryLabelColor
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
        NSSize(width: 10, height: 10)
    }

    override func draw(_ dirtyRect: NSRect) {
        let bounds = self.bounds
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let radius: CGFloat = min(bounds.width, bounds.height) / 2 - 1

        let path = NSBezierPath(ovalIn: CGRect(
            x: center.x - radius,
            y: center.y - radius,
            width: radius * 2,
            height: radius * 2
        ))
        status.color.setFill()
        path.fill()
    }

    private func updatePulse() {
        pulseLayer?.removeFromSuperlayer()
        guard isPulsing && status != .inactive else { return }

        let pulse = CAShapeLayer()
        pulse.bounds = CGRect(x: 0, y: 0, width: 20, height: 20)
        pulse.position = CGPoint(x: bounds.midX, y: bounds.midY)
        pulse.path = CGPath(ellipseIn: pulse.bounds, transform: nil)
        pulse.fillColor = status.color.withAlphaComponent(0.3).cgColor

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
    func addGlassBackground(cornerRadius: CGFloat = MashDeckDesign.Radius.lg) {
        wantsLayer = true
        let glass = NSVisualEffectView(frame: bounds)
        glass.material = .hudWindow
        glass.blendingMode = .behindWindow
        glass.state = .active
        glass.wantsLayer = true
        glass.layer?.cornerRadius = cornerRadius
        glass.layer?.cornerCurve = .continuous
        glass.autoresizingMask = [.width, .height]
        addSubview(glass, positioned: .below, relativeTo: subviews.first)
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
