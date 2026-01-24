import AppKit

enum RadialDirection: Int, CaseIterable {
    case east = 0
    case northEast
    case north
    case northWest
    case west
    case southWest
    case south
    case southEast

    var label: String {
        switch self {
        case .north: return "North"
        case .northEast: return "North East"
        case .east: return "East"
        case .southEast: return "South East"
        case .south: return "South"
        case .southWest: return "South West"
        case .west: return "West"
        case .northWest: return "North West"
        }
    }

    var angleRadians: CGFloat {
        switch self {
        case .east: return 0
        case .northEast: return .pi / 4
        case .north: return .pi / 2
        case .northWest: return 3 * .pi / 4
        case .west: return .pi
        case .southWest: return 5 * .pi / 4
        case .south: return 3 * .pi / 2
        case .southEast: return 7 * .pi / 4
        }
    }

    static func from(x: CGFloat, y: CGFloat) -> RadialDirection? {
        let magnitude = hypot(x, y)
        guard magnitude > 0 else { return nil }
        let angle = atan2(y, x)
        let normalized = angle >= 0 ? angle : (angle + 2 * .pi)
        let sector = Int((normalized + (.pi / 8)) / (.pi / 4)) % 8
        return RadialDirection(rawValue: sector)
    }
}

struct RadialMenuSlot {
    let direction: RadialDirection
    let action: MappingAction
    let label: String
    let icon: String
    let color: NSColor?
    let imagePath: String?

    var displayLabel: String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return trimmed
        }
        return action == .none ? direction.label : action.label
    }
}

final class RadialMenuStore {
    private let defaults: UserDefaults
    private let keyPrefix = "mashdeck.radial."

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func action(for direction: RadialDirection) -> MappingAction {
        let storedValue = defaults.string(forKey: keyPrefix + String(direction.rawValue))
        if let action = MappingAction.fromStorage(storedValue) {
            return action
        }
        return .none
    }

    func setAction(_ action: MappingAction, for direction: RadialDirection) {
        defaults.set(action.storageValue, forKey: keyPrefix + String(direction.rawValue))
    }

    func label(for direction: RadialDirection) -> String {
        defaults.string(forKey: labelKey(for: direction)) ?? ""
    }

    func setLabel(_ label: String, for direction: RadialDirection) {
        defaults.set(label, forKey: labelKey(for: direction))
    }

    func icon(for direction: RadialDirection) -> String {
        defaults.string(forKey: iconKey(for: direction)) ?? ""
    }

    func setIcon(_ icon: String, for direction: RadialDirection) {
        defaults.set(icon, forKey: iconKey(for: direction))
    }

    func color(for direction: RadialDirection) -> NSColor? {
        guard let hex = defaults.string(forKey: colorKey(for: direction)) else { return nil }
        return NSColor(hex: hex)
    }

    func setColor(_ color: NSColor, for direction: RadialDirection) {
        defaults.set(color.hexString, forKey: colorKey(for: direction))
    }

    func imagePath(for direction: RadialDirection) -> String? {
        defaults.string(forKey: imageKey(for: direction))
    }

    func setImagePath(_ path: String, for direction: RadialDirection) {
        defaults.set(path, forKey: imageKey(for: direction))
    }

    func slots() -> [RadialMenuSlot] {
        RadialDirection.allCases.map { direction in
            RadialMenuSlot(
                direction: direction,
                action: action(for: direction),
                label: label(for: direction),
                icon: icon(for: direction),
                color: color(for: direction),
                imagePath: imagePath(for: direction)
            )
        }
    }

    func setActions(_ actions: [RadialDirection: MappingAction]) {
        for (direction, action) in actions {
            defaults.set(action.storageValue, forKey: keyPrefix + String(direction.rawValue))
        }
    }

    func setLabels(_ labels: [RadialDirection: String]) {
        for (direction, label) in labels {
            defaults.set(label, forKey: labelKey(for: direction))
        }
    }

    func setIcons(_ icons: [RadialDirection: String]) {
        for (direction, icon) in icons {
            defaults.set(icon, forKey: iconKey(for: direction))
        }
    }

    func setColors(_ colors: [RadialDirection: NSColor]) {
        for (direction, color) in colors {
            defaults.set(color.hexString, forKey: colorKey(for: direction))
        }
    }

    func setImagePaths(_ paths: [RadialDirection: String]) {
        for (direction, path) in paths {
            defaults.set(path, forKey: imageKey(for: direction))
        }
    }

    func resetToDefaults() {
        for direction in RadialDirection.allCases {
            defaults.removeObject(forKey: keyPrefix + String(direction.rawValue))
            defaults.removeObject(forKey: labelKey(for: direction))
            defaults.removeObject(forKey: iconKey(for: direction))
            defaults.removeObject(forKey: colorKey(for: direction))
            defaults.removeObject(forKey: imageKey(for: direction))
        }
    }

    func defaultAction(for direction: RadialDirection) -> MappingAction {
        _ = direction
        return .none
    }

    func defaultLabel(for direction: RadialDirection) -> String {
        _ = direction
        return ""
    }

    func defaultIcon(for direction: RadialDirection) -> String {
        _ = direction
        return ""
    }

    func defaultColor(for direction: RadialDirection) -> NSColor? {
        _ = direction
        return nil
    }

    func defaultImagePath(for direction: RadialDirection) -> String? {
        _ = direction
        return nil
    }

    private func labelKey(for direction: RadialDirection) -> String {
        "\(keyPrefix)label.\(direction.rawValue)"
    }

    private func iconKey(for direction: RadialDirection) -> String {
        "\(keyPrefix)icon.\(direction.rawValue)"
    }

    private func colorKey(for direction: RadialDirection) -> String {
        "\(keyPrefix)color.\(direction.rawValue)"
    }

    private func imageKey(for direction: RadialDirection) -> String {
        "\(keyPrefix)image.\(direction.rawValue)"
    }
}

final class RadialMenuController {
    private let store: RadialMenuStore
    private let window: RadialMenuPanel
    private let menuView: RadialMenuView
    private let deadzone: CGFloat = 0.35
    private var selectedDirection: RadialDirection? {
        didSet {
            menuView.selectedDirection = selectedDirection
        }
    }

    var onActionSelected: ((MappingAction, RadialDirection) -> Void)?

    init(store: RadialMenuStore) {
        self.store = store
        self.menuView = RadialMenuView(frame: .zero)

        let contentRect = NSRect(x: 0, y: 0, width: 420, height: 420)
        let panel = RadialMenuPanel(contentRect: contentRect, styleMask: [.borderless], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .fullScreenAuxiliary]
        panel.ignoresMouseEvents = true
        panel.contentView = menuView
        self.window = panel

        refreshSlots()
    }

    var isVisible: Bool {
        window.isVisible
    }

    func toggle() {
        if isVisible {
            hide()
        } else {
            show()
        }
    }

    func show() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.refreshSlots()
            self.selectedDirection = nil
            self.centerWindow()
            NSApp.activate(ignoringOtherApps: true)
            self.window.makeKeyAndOrderFront(nil)
            self.menuView.animateIn()
        }
    }

    func hide() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.menuView.animateOut { [weak self] in
                self?.window.orderOut(nil)
            }
            self.selectedDirection = nil
        }
    }

    func updateDirection(x: CGFloat, y: CGFloat) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.updateDirection(x: x, y: y)
            }
            return
        }
        let magnitude = hypot(x, y)
        guard magnitude >= deadzone else { return }
        if let direction = RadialDirection.from(x: x, y: y) {
            selectedDirection = direction
        }
    }

    func confirmSelection() {
        guard let direction = selectedDirection else { return }
        let action = store.action(for: direction)
        onActionSelected?(action, direction)
        hide()
    }

    func cancel() {
        hide()
    }

    private func refreshSlots() {
        menuView.slots = store.slots()
    }

    private func centerWindow() {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        let size = window.frame.size
        let origin = NSPoint(x: screenFrame.midX - size.width / 2, y: screenFrame.midY - size.height / 2)
        window.setFrameOrigin(origin)
    }
}

final class RadialMenuPanel: NSPanel {
    override var canBecomeKey: Bool {
        true
    }

    override var canBecomeMain: Bool {
        true
    }
}

// MARK: - Redesigned Radial Menu View

final class RadialMenuView: NSView {
    var slots: [RadialMenuSlot] = [] {
        didSet { needsDisplay = true }
    }
    var selectedDirection: RadialDirection? {
        didSet {
            if oldValue != selectedDirection {
                animateSelection()
            }
            needsDisplay = true
        }
    }

    private var animationProgress: CGFloat = 0.0
    private var selectionPulse: CGFloat = 0.0
    private var displayLink: CVDisplayLink?
    private var lastRenderTime: CFTimeInterval = 0

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        setupDisplayLink()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        if let displayLink = displayLink {
            CVDisplayLinkStop(displayLink)
        }
    }

    private func setupDisplayLink() {
        CVDisplayLinkCreateWithActiveCGDisplays(&displayLink)
        guard let displayLink = displayLink else { return }

        let callback: CVDisplayLinkOutputCallback = { _, _, _, _, _, userInfo -> CVReturn in
            let view = Unmanaged<RadialMenuView>.fromOpaque(userInfo!).takeUnretainedValue()
            DispatchQueue.main.async {
                view.updateAnimation()
            }
            return kCVReturnSuccess
        }

        CVDisplayLinkSetOutputCallback(displayLink, callback, Unmanaged.passUnretained(self).toOpaque())
    }

    func animateIn() {
        animationProgress = 0.0
        if let displayLink = displayLink {
            CVDisplayLinkStart(displayLink)
        }
    }

    func animateOut(completion: @escaping () -> Void) {
        // Quick fade out
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.15
            self.animator().alphaValue = 0.0
        }, completionHandler: {
            self.alphaValue = 1.0
            completion()
        })
    }

    private func updateAnimation() {
        let targetProgress: CGFloat = 1.0
        animationProgress += (targetProgress - animationProgress) * 0.15

        if selectedDirection != nil {
            selectionPulse += 0.08
        } else {
            selectionPulse = 0
        }

        if animationProgress > 0.99 && selectedDirection == nil {
            if let displayLink = displayLink {
                CVDisplayLinkStop(displayLink)
            }
        }

        needsDisplay = true
    }

    private func animateSelection() {
        selectionPulse = 0
        if let displayLink = displayLink, !CVDisplayLinkIsRunning(displayLink) {
            CVDisplayLinkStart(displayLink)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let bounds = self.bounds
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let size = min(bounds.width, bounds.height)
        let outerRadius = size * 0.42
        let innerRadius = size * 0.15
        let segmentGap: CGFloat = 2

        // Draw background with blur effect simulation
        drawBackground(context: context, bounds: bounds, center: center, radius: outerRadius)

        // Draw segments
        for (index, slot) in slots.enumerated() {
            drawSegment(
                context: context,
                slot: slot,
                index: index,
                center: center,
                innerRadius: innerRadius,
                outerRadius: outerRadius,
                gap: segmentGap
            )
        }

        // Draw center hub
        drawCenterHub(context: context, center: center, radius: innerRadius)

        // Draw selection indicator if needed
        if let direction = selectedDirection {
            drawSelectionIndicator(context: context, direction: direction, center: center, outerRadius: outerRadius)
        }
    }

    private func drawBackground(context: CGContext, bounds: CGRect, center: CGPoint, radius: CGFloat) {
        let scale = animationProgress

        // Outer glow ring
        let glowRadius = radius + 30 * scale
        let glowColors = [
            MashDeckDesign.Colors.accentCyan.withAlphaComponent(0.0).cgColor,
            MashDeckDesign.Colors.accentCyan.withAlphaComponent(0.08 * scale).cgColor,
            MashDeckDesign.Colors.accentViolet.withAlphaComponent(0.05 * scale).cgColor,
            MashDeckDesign.Colors.accentViolet.withAlphaComponent(0.0).cgColor
        ]
        let glowGradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: glowColors as CFArray,
            locations: [0.0, 0.5, 0.8, 1.0]
        )!
        context.drawRadialGradient(
            glowGradient,
            startCenter: center,
            startRadius: radius * 0.8,
            endCenter: center,
            endRadius: glowRadius,
            options: []
        )

        // Main background circle
        let bgPath = CGMutablePath()
        bgPath.addEllipse(in: CGRect(
            x: center.x - radius - 10,
            y: center.y - radius - 10,
            width: (radius + 10) * 2,
            height: (radius + 10) * 2
        ))

        context.saveGState()
        context.addPath(bgPath)
        context.setFillColor(MashDeckDesign.Colors.backgroundDeep.withAlphaComponent(0.85 * scale).cgColor)
        context.fillPath()
        context.restoreGState()

        // Subtle grid pattern
        context.saveGState()
        context.addPath(bgPath)
        context.clip()
        drawGridPattern(context: context, bounds: bounds, alpha: 0.03 * scale)
        context.restoreGState()
    }

    private func drawGridPattern(context: CGContext, bounds: CGRect, alpha: CGFloat) {
        let spacing: CGFloat = 20
        context.setStrokeColor(NSColor.white.withAlphaComponent(alpha).cgColor)
        context.setLineWidth(0.5)

        for x in stride(from: 0, to: bounds.width, by: spacing) {
            context.move(to: CGPoint(x: x, y: 0))
            context.addLine(to: CGPoint(x: x, y: bounds.height))
        }
        for y in stride(from: 0, to: bounds.height, by: spacing) {
            context.move(to: CGPoint(x: 0, y: y))
            context.addLine(to: CGPoint(x: bounds.width, y: y))
        }
        context.strokePath()
    }

    private func drawSegment(
        context: CGContext,
        slot: RadialMenuSlot,
        index: Int,
        center: CGPoint,
        innerRadius: CGFloat,
        outerRadius: CGFloat,
        gap: CGFloat
    ) {
        let isSelected = slot.direction == selectedDirection
        let segmentAngle: CGFloat = .pi / 4
        let gapAngle = gap / outerRadius
        let startAngle = slot.direction.angleRadians - segmentAngle / 2 + gapAngle
        let endAngle = slot.direction.angleRadians + segmentAngle / 2 - gapAngle

        // Segment scale animation
        let baseScale = animationProgress
        let selectionScale: CGFloat = isSelected ? 1.0 + sin(selectionPulse) * 0.02 : 1.0
        let scale = baseScale * selectionScale

        let scaledOuter = innerRadius + (outerRadius - innerRadius) * scale
        let scaledInner = innerRadius * scale

        // Create segment path
        let path = CGMutablePath()
        path.addArc(center: center, radius: scaledOuter, startAngle: startAngle, endAngle: endAngle, clockwise: false)
        path.addArc(center: center, radius: scaledInner, startAngle: endAngle, endAngle: startAngle, clockwise: true)
        path.closeSubpath()

        // Get slot color with fallback to design system colors
        let baseColor = slot.color ?? MashDeckDesign.Colors.radialSlotColors[index % MashDeckDesign.Colors.radialSlotColors.count]
        let fillAlpha: CGFloat = isSelected ? 0.85 : 0.55
        let fillColor = baseColor.withAlphaComponent(fillAlpha * scale)

        // Draw segment fill with gradient
        context.saveGState()
        context.addPath(path)
        context.clip()

        let gradientColors = [
            fillColor.cgColor,
            fillColor.blended(withFraction: 0.3, of: MashDeckDesign.Colors.backgroundDeep)?.cgColor ?? fillColor.cgColor
        ]
        let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: gradientColors as CFArray,
            locations: [0.0, 1.0]
        )!

        let gradientStart = CGPoint(
            x: center.x + cos(slot.direction.angleRadians) * scaledInner,
            y: center.y + sin(slot.direction.angleRadians) * scaledInner
        )
        let gradientEnd = CGPoint(
            x: center.x + cos(slot.direction.angleRadians) * scaledOuter,
            y: center.y + sin(slot.direction.angleRadians) * scaledOuter
        )

        context.drawLinearGradient(gradient, start: gradientStart, end: gradientEnd, options: [])
        context.restoreGState()

        // Draw segment border
        context.addPath(path)
        let borderColor = isSelected ? baseColor : MashDeckDesign.Colors.borderMedium
        context.setStrokeColor(borderColor.withAlphaComponent(scale).cgColor)
        context.setLineWidth(isSelected ? 2 : 1)
        context.strokePath()

        // Draw glow for selected segment
        if isSelected {
            context.saveGState()
            let glowPath = CGMutablePath()
            glowPath.addArc(center: center, radius: scaledOuter + 4, startAngle: startAngle - 0.05, endAngle: endAngle + 0.05, clockwise: false)
            context.addPath(glowPath)
            context.setStrokeColor(baseColor.withAlphaComponent(0.6 * scale).cgColor)
            context.setLineWidth(6)
            context.strokePath()
            context.restoreGState()
        }

        // Draw content (icon and label)
        let contentRadius = (scaledInner + scaledOuter) / 2
        let contentPoint = CGPoint(
            x: center.x + cos(slot.direction.angleRadians) * contentRadius,
            y: center.y + sin(slot.direction.angleRadians) * contentRadius
        )

        drawSlotContent(slot: slot, at: contentPoint, isSelected: isSelected, alpha: scale)
    }

    private func drawSlotContent(slot: RadialMenuSlot, at point: CGPoint, isSelected: Bool, alpha: CGFloat) {
        let textColor = isSelected ? NSColor.white : MashDeckDesign.Colors.textPrimary
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byTruncatingTail

        // Draw custom image if available
        if let imagePath = slot.imagePath, !imagePath.isEmpty, let image = NSImage(contentsOfFile: imagePath) {
            let imageSize: CGFloat = 28
            let imageRect = CGRect(
                x: point.x - imageSize / 2,
                y: point.y + 2,
                width: imageSize,
                height: imageSize
            )
            image.draw(in: imageRect, from: .zero, operation: .sourceOver, fraction: alpha)
        }

        // Draw icon
        let icon = slot.icon.trimmingCharacters(in: .whitespacesAndNewlines)
        if !icon.isEmpty {
            let iconAttributes: [NSAttributedString.Key: Any] = [
                .font: MashDeckDesign.Typography.icon(size: 22),
                .foregroundColor: textColor.withAlphaComponent(alpha),
                .paragraphStyle: paragraph
            ]
            let iconRect = CGRect(x: point.x - 20, y: point.y, width: 40, height: 26)
            icon.draw(in: iconRect, withAttributes: iconAttributes)
        }

        // Draw label
        let labelAttributes: [NSAttributedString.Key: Any] = [
            .font: MashDeckDesign.Typography.caption(size: 10),
            .foregroundColor: textColor.withAlphaComponent(alpha * 0.9),
            .paragraphStyle: paragraph
        ]
        let label = slot.displayLabel
        let labelRect = CGRect(x: point.x - 40, y: point.y - 22, width: 80, height: 18)
        label.draw(in: labelRect, withAttributes: labelAttributes)
    }

    private func drawCenterHub(context: CGContext, center: CGPoint, radius: CGFloat) {
        let scale = animationProgress
        let scaledRadius = radius * scale

        // Hub background
        let hubPath = CGMutablePath()
        hubPath.addEllipse(in: CGRect(
            x: center.x - scaledRadius,
            y: center.y - scaledRadius,
            width: scaledRadius * 2,
            height: scaledRadius * 2
        ))

        // Gradient fill for hub
        let hubColors = [
            MashDeckDesign.Colors.backgroundTertiary.cgColor,
            MashDeckDesign.Colors.backgroundSecondary.cgColor
        ]
        let hubGradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: hubColors as CFArray,
            locations: [0.0, 1.0]
        )!

        context.saveGState()
        context.addPath(hubPath)
        context.clip()
        context.drawRadialGradient(
            hubGradient,
            startCenter: center,
            startRadius: 0,
            endCenter: center,
            endRadius: scaledRadius,
            options: []
        )
        context.restoreGState()

        // Hub border with glow
        context.addPath(hubPath)
        context.setStrokeColor(MashDeckDesign.Colors.accentCyan.withAlphaComponent(0.5 * scale).cgColor)
        context.setLineWidth(2)
        context.strokePath()

        // Center text
        let title = selectedDirection?.label ?? "Select"
        let titleAttributes: [NSAttributedString.Key: Any] = [
            .font: MashDeckDesign.Typography.mono(size: 11),
            .foregroundColor: MashDeckDesign.Colors.textSecondary.withAlphaComponent(scale)
        ]
        let titleSize = title.size(withAttributes: titleAttributes)
        let titleRect = CGRect(
            x: center.x - titleSize.width / 2,
            y: center.y - titleSize.height / 2,
            width: titleSize.width,
            height: titleSize.height
        )
        title.draw(in: titleRect, withAttributes: titleAttributes)
    }

    private func drawSelectionIndicator(context: CGContext, direction: RadialDirection, center: CGPoint, outerRadius: CGFloat) {
        let angle = direction.angleRadians
        let indicatorRadius = outerRadius + 15

        // Animated pulse ring
        let pulseScale = 1.0 + sin(selectionPulse * 2) * 0.1
        let pulseRadius = indicatorRadius * pulseScale

        let indicatorPath = CGMutablePath()
        indicatorPath.addEllipse(in: CGRect(
            x: center.x + cos(angle) * indicatorRadius - 6,
            y: center.y + sin(angle) * indicatorRadius - 6,
            width: 12,
            height: 12
        ))

        // Outer glow
        context.saveGState()
        context.addEllipse(in: CGRect(
            x: center.x + cos(angle) * indicatorRadius - 10 * pulseScale,
            y: center.y + sin(angle) * indicatorRadius - 10 * pulseScale,
            width: 20 * pulseScale,
            height: 20 * pulseScale
        ))
        context.setFillColor(MashDeckDesign.Colors.accentCyan.withAlphaComponent(0.3).cgColor)
        context.fillPath()
        context.restoreGState()

        // Core indicator
        context.addPath(indicatorPath)
        context.setFillColor(MashDeckDesign.Colors.accentCyan.cgColor)
        context.fillPath()
    }
}

// MARK: - NSColor Extension

extension NSColor {
    var hexString: String {
        let color = usingColorSpace(.deviceRGB) ?? self
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        let r = Int(round(red * 255))
        let g = Int(round(green * 255))
        let b = Int(round(blue * 255))
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    convenience init?(hex: String) {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        guard cleaned.count == 6, let value = Int(cleaned, radix: 16) else { return nil }
        let r = CGFloat((value >> 16) & 0xFF) / 255.0
        let g = CGFloat((value >> 8) & 0xFF) / 255.0
        let b = CGFloat(value & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: 1.0)
    }
}
