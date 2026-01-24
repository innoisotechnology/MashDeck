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

        let contentRect = NSRect(x: 0, y: 0, width: 360, height: 360)
        let panel = RadialMenuPanel(contentRect: contentRect, styleMask: [.borderless], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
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
        }
    }

    func hide() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.window.orderOut(nil)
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

final class RadialMenuView: NSView {
    var slots: [RadialMenuSlot] = [] {
        didSet { needsDisplay = true }
    }
    var selectedDirection: RadialDirection? {
        didSet { needsDisplay = true }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        let bounds = self.bounds
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let radius = min(bounds.width, bounds.height) * 0.34
        let itemRadius = min(bounds.width, bounds.height) * 0.12

        NSColor(calibratedWhite: 0.05, alpha: 0.65).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 28, yRadius: 28).fill()

        for slot in slots {
            let angle = slot.direction.angleRadians
            let point = CGPoint(
                x: center.x + cos(angle) * radius,
                y: center.y + sin(angle) * radius
            )
            let itemRect = CGRect(
                x: point.x - itemRadius,
                y: point.y - itemRadius,
                width: itemRadius * 2,
                height: itemRadius * 2
            )

            let isSelected = slot.direction == selectedDirection
            let baseColor = slot.color ?? NSColor.systemTeal
            let fillColor = isSelected ? baseColor.withAlphaComponent(0.9) : baseColor.withAlphaComponent(0.6)
            fillColor.setFill()
            NSBezierPath(ovalIn: itemRect).fill()

            let textColor = isSelected ? NSColor.white : NSColor(calibratedWhite: 0.95, alpha: 0.9)
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center

            if let imagePath = slot.imagePath, !imagePath.isEmpty, let image = NSImage(contentsOfFile: imagePath) {
                let imageRect = CGRect(
                    x: itemRect.midX - 12,
                    y: itemRect.midY - 4,
                    width: 24,
                    height: 24
                )
                image.draw(in: imageRect)
            }

            let icon = slot.icon.trimmingCharacters(in: .whitespacesAndNewlines)
            if !icon.isEmpty {
                let iconAttributes: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: 18, weight: .regular),
                    .foregroundColor: textColor,
                    .paragraphStyle: paragraph
                ]
                let iconRect = CGRect(
                    x: itemRect.minX + 4,
                    y: itemRect.midY - 4,
                    width: itemRect.width - 8,
                    height: 20
                )
                icon.draw(in: iconRect, withAttributes: iconAttributes)
            }

            let labelAttributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 10, weight: .semibold),
                .foregroundColor: textColor,
                .paragraphStyle: paragraph
            ]
            let label = slot.displayLabel
            let labelRect = CGRect(
                x: itemRect.minX + 4,
                y: itemRect.minY + 6,
                width: itemRect.width - 8,
                height: 24
            )
            label.draw(in: labelRect, withAttributes: labelAttributes)
        }

        let titleAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13, weight: .medium),
            .foregroundColor: NSColor(calibratedWhite: 0.9, alpha: 0.8)
        ]
        let title = "Eight Directions"
        let titleSize = title.size(withAttributes: titleAttributes)
        let titleRect = CGRect(
            x: center.x - titleSize.width / 2,
            y: center.y - titleSize.height / 2,
            width: titleSize.width,
            height: titleSize.height
        )
        title.draw(in: titleRect, withAttributes: titleAttributes)
    }
}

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
