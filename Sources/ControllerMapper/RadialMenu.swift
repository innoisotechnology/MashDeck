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
    private let focusRestoreDelay: TimeInterval = 0.12
    private var previousApp: NSRunningApplication?
    private var defaultsObserver: Any?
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
        let panel = RadialMenuPanel(contentRect: contentRect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .fullScreenAuxiliary]
        panel.ignoresMouseEvents = true
        panel.contentView = menuView
        self.window = panel

        refreshSlots()
        defaultsObserver = DistributedNotificationCenter.default().addObserver(
            forName: ConfigCLI.notificationName,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshSlots()
        }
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
            self.previousApp = NSWorkspace.shared.frontmostApplication
            self.centerWindow()
            self.window.orderFrontRegardless()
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
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.confirmSelection()
            }
            return
        }
        guard let direction = selectedDirection else { return }
        let action = store.action(for: direction)
        closeImmediately()
        restorePreviousFocus()
        DispatchQueue.main.asyncAfter(deadline: .now() + focusRestoreDelay) { [weak self] in
            self?.onActionSelected?(action, direction)
        }
    }

    func cancel() {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.cancel()
            }
            return
        }
        closeImmediately()
        restorePreviousFocus()
    }

    func restorePreviousFocus() {
        guard let previousApp else { return }
        if previousApp.bundleIdentifier == Bundle.main.bundleIdentifier {
            return
        }
        _ = previousApp.activate(options: [.activateIgnoringOtherApps])
    }

    private func refreshSlots() {
        menuView.slots = store.slots()
    }

    private func closeImmediately() {
        window.orderOut(nil)
        selectedDirection = nil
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
        false
    }

    override var canBecomeMain: Bool {
        false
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

        // Soft outer shadow/glow for depth
        let shadowRadius = radius + 20 * scale
        let shadowColors = [
            NSColor.black.withAlphaComponent(0.0).cgColor,
            NSColor.black.withAlphaComponent(0.15 * scale).cgColor
        ]
        let shadowGradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: shadowColors as CFArray,
            locations: [0.7, 1.0]
        )!
        context.drawRadialGradient(
            shadowGradient,
            startCenter: center,
            startRadius: radius * 0.9,
            endCenter: center,
            endRadius: shadowRadius,
            options: []
        )

        // Main glass background circle
        let bgPath = CGMutablePath()
        bgPath.addEllipse(in: CGRect(
            x: center.x - radius - 8,
            y: center.y - radius - 8,
            width: (radius + 8) * 2,
            height: (radius + 8) * 2
        ))

        // Glass fill with translucent appearance
        context.saveGState()
        context.addPath(bgPath)
        let isDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let bgColor = isDark
            ? NSColor(white: 0.12, alpha: 0.92 * scale)
            : NSColor(white: 0.98, alpha: 0.92 * scale)
        context.setFillColor(bgColor.cgColor)
        context.fillPath()
        context.restoreGState()

        // Subtle specular highlight on top edge
        context.saveGState()
        let highlightPath = CGMutablePath()
        highlightPath.addEllipse(in: CGRect(
            x: center.x - radius,
            y: center.y - radius,
            width: radius * 2,
            height: radius * 2
        ))
        context.addPath(highlightPath)
        context.clip()

        let highlightColors = [
            NSColor.white.withAlphaComponent(0.15 * scale).cgColor,
            NSColor.white.withAlphaComponent(0.0).cgColor
        ]
        let highlightGradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: highlightColors as CFArray,
            locations: [0.0, 0.5]
        )!
        context.drawLinearGradient(
            highlightGradient,
            start: CGPoint(x: center.x, y: center.y + radius),
            end: CGPoint(x: center.x, y: center.y - radius * 0.3),
            options: []
        )
        context.restoreGState()

        // Subtle border ring
        context.addPath(bgPath)
        let borderColor = isDark
            ? NSColor.white.withAlphaComponent(0.15 * scale)
            : NSColor.black.withAlphaComponent(0.08 * scale)
        context.setStrokeColor(borderColor.cgColor)
        context.setLineWidth(0.5)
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

        // Segment scale animation - more subtle for Liquid Glass
        let baseScale = animationProgress
        let selectionScale: CGFloat = isSelected ? 1.0 + sin(selectionPulse) * 0.015 : 1.0
        let scale = baseScale * selectionScale

        let scaledOuter = innerRadius + (outerRadius - innerRadius) * scale
        let scaledInner = innerRadius * scale

        // Create segment path
        let path = CGMutablePath()
        path.addArc(center: center, radius: scaledOuter, startAngle: startAngle, endAngle: endAngle, clockwise: false)
        path.addArc(center: center, radius: scaledInner, startAngle: endAngle, endAngle: startAngle, clockwise: true)
        path.closeSubpath()

        // Get slot color with fallback to system colors
        let baseColor = slot.color ?? MashDeckDesign.Colors.radialSlotColors[index % MashDeckDesign.Colors.radialSlotColors.count]

        // Liquid Glass style: translucent tinted fill
        let isDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let fillAlpha: CGFloat = isSelected ? 0.35 : 0.18
        let tintColor = baseColor.withAlphaComponent(fillAlpha * scale)

        // Draw segment fill with subtle tint
        context.saveGState()
        context.addPath(path)
        context.setFillColor(tintColor.cgColor)
        context.fillPath()
        context.restoreGState()

        // Draw subtle inner highlight for glass effect
        context.saveGState()
        context.addPath(path)
        context.clip()

        let highlightColors = [
            NSColor.white.withAlphaComponent(isSelected ? 0.12 * scale : 0.06 * scale).cgColor,
            NSColor.white.withAlphaComponent(0.0).cgColor
        ]
        let highlightGradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: highlightColors as CFArray,
            locations: [0.0, 0.6]
        )!

        let gradientStart = CGPoint(
            x: center.x + cos(slot.direction.angleRadians) * scaledInner,
            y: center.y + sin(slot.direction.angleRadians) * scaledInner
        )
        let gradientEnd = CGPoint(
            x: center.x + cos(slot.direction.angleRadians) * scaledOuter,
            y: center.y + sin(slot.direction.angleRadians) * scaledOuter
        )
        context.drawLinearGradient(highlightGradient, start: gradientEnd, end: gradientStart, options: [])
        context.restoreGState()

        // Draw segment border - subtle for unselected, accent for selected
        context.addPath(path)
        let borderAlpha: CGFloat = isSelected ? 0.6 : (isDark ? 0.15 : 0.1)
        let borderColor = isSelected ? baseColor.withAlphaComponent(borderAlpha * scale) : (isDark ? NSColor.white : NSColor.black).withAlphaComponent(borderAlpha * scale)
        context.setStrokeColor(borderColor.cgColor)
        context.setLineWidth(isSelected ? 1.5 : 0.5)
        context.strokePath()

        // Soft inner glow for selected segment
        if isSelected {
            context.saveGState()
            context.addPath(path)
            context.clip()
            let glowColors = [
                baseColor.withAlphaComponent(0.0).cgColor,
                baseColor.withAlphaComponent(0.15 * scale).cgColor
            ]
            let glowGradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: glowColors as CFArray,
                locations: [0.3, 1.0]
            )!
            context.drawLinearGradient(glowGradient, start: gradientStart, end: gradientEnd, options: [])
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
        let isDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua

        // Hub background path
        let hubPath = CGMutablePath()
        hubPath.addEllipse(in: CGRect(
            x: center.x - scaledRadius,
            y: center.y - scaledRadius,
            width: scaledRadius * 2,
            height: scaledRadius * 2
        ))

        // Glass fill for hub
        context.saveGState()
        context.addPath(hubPath)
        let hubColor = isDark
            ? NSColor(white: 0.18, alpha: 0.95 * scale)
            : NSColor(white: 0.96, alpha: 0.95 * scale)
        context.setFillColor(hubColor.cgColor)
        context.fillPath()
        context.restoreGState()

        // Top specular highlight
        context.saveGState()
        context.addPath(hubPath)
        context.clip()
        let highlightColors = [
            NSColor.white.withAlphaComponent(0.25 * scale).cgColor,
            NSColor.white.withAlphaComponent(0.0).cgColor
        ]
        let highlightGradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: highlightColors as CFArray,
            locations: [0.0, 0.6]
        )!
        context.drawLinearGradient(
            highlightGradient,
            start: CGPoint(x: center.x, y: center.y + scaledRadius),
            end: CGPoint(x: center.x, y: center.y),
            options: []
        )
        context.restoreGState()

        // Subtle hub border
        context.addPath(hubPath)
        let borderColor = isDark
            ? NSColor.white.withAlphaComponent(0.2 * scale)
            : NSColor.black.withAlphaComponent(0.1 * scale)
        context.setStrokeColor(borderColor.cgColor)
        context.setLineWidth(0.5)
        context.strokePath()

        // Center text with system accent color when selected
        let title = selectedDirection?.label ?? "Select"
        let textColor = selectedDirection != nil
            ? NSColor.controlAccentColor.withAlphaComponent(scale)
            : MashDeckDesign.Colors.textSecondary.withAlphaComponent(scale)
        let titleAttributes: [NSAttributedString.Key: Any] = [
            .font: MashDeckDesign.Typography.rounded(size: 11, weight: .medium),
            .foregroundColor: textColor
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
        let indicatorRadius = outerRadius + 12
        let accentColor = NSColor.controlAccentColor

        // Subtle animated pulse
        let pulseScale = 1.0 + sin(selectionPulse * 1.5) * 0.08

        // Soft outer glow
        context.saveGState()
        context.addEllipse(in: CGRect(
            x: center.x + cos(angle) * indicatorRadius - 8 * pulseScale,
            y: center.y + sin(angle) * indicatorRadius - 8 * pulseScale,
            width: 16 * pulseScale,
            height: 16 * pulseScale
        ))
        context.setFillColor(accentColor.withAlphaComponent(0.25).cgColor)
        context.fillPath()
        context.restoreGState()

        // Glass-style indicator dot
        let indicatorPath = CGMutablePath()
        indicatorPath.addEllipse(in: CGRect(
            x: center.x + cos(angle) * indicatorRadius - 5,
            y: center.y + sin(angle) * indicatorRadius - 5,
            width: 10,
            height: 10
        ))

        // Fill with accent color
        context.addPath(indicatorPath)
        context.setFillColor(accentColor.cgColor)
        context.fillPath()

        // Specular highlight on indicator
        let highlightPath = CGMutablePath()
        highlightPath.addEllipse(in: CGRect(
            x: center.x + cos(angle) * indicatorRadius - 3,
            y: center.y + sin(angle) * indicatorRadius,
            width: 4,
            height: 3
        ))
        context.addPath(highlightPath)
        context.setFillColor(NSColor.white.withAlphaComponent(0.5).cgColor)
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
