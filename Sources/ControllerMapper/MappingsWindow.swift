import AppKit
import UniformTypeIdentifiers

final class MappingsWindowController: NSWindowController {
    private static let defaultSize = NSSize(width: 1000, height: 800)
    private static let minimumSize = NSSize(width: 900, height: 700)

    init(store: MappingStore) {
        let viewController = MappingsViewController(store: store)
        let window = NSWindow(contentViewController: viewController)
        window.title = ""
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.setContentSize(Self.defaultSize)
        window.minSize = Self.minimumSize
        // Transparent window for Liquid Glass effect
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.center()
        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func showWindow(_ sender: Any?) {
        if let window = window {
            window.minSize = Self.minimumSize
            window.setContentSize(Self.defaultSize)
            window.center()
        }
        super.showWindow(sender)
    }

    func selectTab(identifier: String) {
        guard let viewController = contentViewController as? MappingsViewController else { return }
        viewController.selectTab(identifier: identifier)
    }
}

final class MappingsTabViewController: NSViewController {
    enum ScrollBehavior {
        case outer
        case locked
    }

    private let stack: NSStackView
    private let scrollView: NSScrollView
    private let scrollBehavior: ScrollBehavior

    init(title: String, stack: NSStackView, scrollBehavior: ScrollBehavior = .outer) {
        self.stack = stack
        self.scrollView = NSScrollView()
        self.scrollBehavior = scrollBehavior
        super.init(nibName: nil, bundle: nil)
        self.title = title
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        scrollView.hasVerticalScroller = true
        scrollView.scrollerStyle = .overlay
        scrollView.drawsBackground = false
        scrollView.backgroundColor = .clear
        // Ensure content view is also transparent
        scrollView.contentView.drawsBackground = false
        scrollView.documentView = stack
        stack.translatesAutoresizingMaskIntoConstraints = true
        view = scrollView
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        let contentSize = scrollView.contentSize
        let fittingHeight = stack.fittingSize.height
        let height = scrollBehavior == .outer ? max(contentSize.height, fittingHeight) : contentSize.height
        let width = max(contentSize.width, scrollView.bounds.width)
        stack.frame = NSRect(x: 0, y: 0, width: width, height: height)
    }
}

// MARK: - Radial Config Preview (Redesigned)

final class RadialConfigPreview: NSView {
    var slots: [RadialMenuSlot] = [] {
        didSet { needsDisplay = true }
    }
    var selectedDirection: RadialDirection? {
        didSet { needsDisplay = true }
    }
    var onSelect: ((RadialDirection) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let bounds = self.bounds
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let outerRadius = min(bounds.width, bounds.height) * 0.44
        let innerRadius = outerRadius * 0.25

        // Background
        drawBackground(context: context, bounds: bounds, center: center, radius: outerRadius)

        // Draw segments
        for (index, slot) in slots.enumerated() {
            drawSegment(context: context, slot: slot, index: index, center: center, innerRadius: innerRadius, outerRadius: outerRadius)
        }

        // Center hub
        drawCenterHub(context: context, center: center, radius: innerRadius)
    }

    private func drawBackground(context: CGContext, bounds: CGRect, center: CGPoint, radius: CGFloat) {
        let isDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua

        // Soft outer shadow for depth
        let shadowColors = [
            NSColor.black.withAlphaComponent(0.0).cgColor,
            NSColor.black.withAlphaComponent(0.1).cgColor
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
            endRadius: radius + 15,
            options: []
        )

        // Glass background circle
        let bgPath = CGMutablePath()
        bgPath.addEllipse(in: CGRect(
            x: center.x - radius - 4,
            y: center.y - radius - 4,
            width: (radius + 4) * 2,
            height: (radius + 4) * 2
        ))
        let bgColor = isDark
            ? NSColor(white: 0.14, alpha: 0.9)
            : NSColor(white: 0.96, alpha: 0.9)
        context.addPath(bgPath)
        context.setFillColor(bgColor.cgColor)
        context.fillPath()

        // Top specular highlight
        context.saveGState()
        context.addPath(bgPath)
        context.clip()
        let highlightColors = [
            NSColor.white.withAlphaComponent(0.12).cgColor,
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
            end: CGPoint(x: center.x, y: center.y - radius * 0.2),
            options: []
        )
        context.restoreGState()

        // Subtle border
        context.addPath(bgPath)
        let borderColor = isDark
            ? NSColor.white.withAlphaComponent(0.12)
            : NSColor.black.withAlphaComponent(0.08)
        context.setStrokeColor(borderColor.cgColor)
        context.setLineWidth(0.5)
        context.strokePath()
    }

    private func drawSegment(context: CGContext, slot: RadialMenuSlot, index: Int, center: CGPoint, innerRadius: CGFloat, outerRadius: CGFloat) {
        let isSelected = slot.direction == selectedDirection
        let isDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let segmentAngle: CGFloat = .pi / 4
        let gap: CGFloat = 2 / outerRadius
        let startAngle = slot.direction.angleRadians - segmentAngle / 2 + gap
        let endAngle = slot.direction.angleRadians + segmentAngle / 2 - gap

        // Create segment path
        let path = CGMutablePath()
        path.addArc(center: center, radius: outerRadius, startAngle: startAngle, endAngle: endAngle, clockwise: false)
        path.addArc(center: center, radius: innerRadius, startAngle: endAngle, endAngle: startAngle, clockwise: true)
        path.closeSubpath()

        // Get color - use system colors
        let baseColor = slot.color ?? MashDeckDesign.Colors.radialSlotColors[index % MashDeckDesign.Colors.radialSlotColors.count]

        // Liquid Glass style: translucent tint
        let fillAlpha: CGFloat = isSelected ? 0.35 : 0.18
        let tintColor = baseColor.withAlphaComponent(fillAlpha)

        // Fill with tint
        context.saveGState()
        context.addPath(path)
        context.setFillColor(tintColor.cgColor)
        context.fillPath()
        context.restoreGState()

        // Inner highlight for glass effect
        context.saveGState()
        context.addPath(path)
        context.clip()
        let highlightColors = [
            NSColor.white.withAlphaComponent(isSelected ? 0.12 : 0.06).cgColor,
            NSColor.white.withAlphaComponent(0.0).cgColor
        ]
        let highlightGradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: highlightColors as CFArray,
            locations: [0.0, 0.6]
        )!
        let gradientStart = CGPoint(
            x: center.x + cos(slot.direction.angleRadians) * innerRadius,
            y: center.y + sin(slot.direction.angleRadians) * innerRadius
        )
        let gradientEnd = CGPoint(
            x: center.x + cos(slot.direction.angleRadians) * outerRadius,
            y: center.y + sin(slot.direction.angleRadians) * outerRadius
        )
        context.drawLinearGradient(highlightGradient, start: gradientEnd, end: gradientStart, options: [])
        context.restoreGState()

        // Border - subtle for unselected, accent for selected
        context.addPath(path)
        let borderAlpha: CGFloat = isSelected ? 0.6 : (isDark ? 0.15 : 0.1)
        let borderColor = isSelected ? baseColor.withAlphaComponent(borderAlpha) : (isDark ? NSColor.white : NSColor.black).withAlphaComponent(borderAlpha)
        context.setStrokeColor(borderColor.cgColor)
        context.setLineWidth(isSelected ? 1.5 : 0.5)
        context.strokePath()

        // Soft inner glow for selected
        if isSelected {
            context.saveGState()
            context.addPath(path)
            context.clip()
            let glowColors = [
                baseColor.withAlphaComponent(0.0).cgColor,
                baseColor.withAlphaComponent(0.15).cgColor
            ]
            let glowGradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: glowColors as CFArray,
                locations: [0.3, 1.0]
            )!
            context.drawLinearGradient(glowGradient, start: gradientStart, end: gradientEnd, options: [])
            context.restoreGState()
        }

        // Content
        let contentRadius = (innerRadius + outerRadius) / 2
        let contentPoint = CGPoint(
            x: center.x + cos(slot.direction.angleRadians) * contentRadius,
            y: center.y + sin(slot.direction.angleRadians) * contentRadius
        )
        drawSlotLabel(slot, at: contentPoint, isSelected: isSelected)
    }

    private func drawCenterHub(context: CGContext, center: CGPoint, radius: CGFloat) {
        let isDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua

        let hubPath = CGMutablePath()
        hubPath.addEllipse(in: CGRect(
            x: center.x - radius,
            y: center.y - radius,
            width: radius * 2,
            height: radius * 2
        ))

        // Glass fill
        let hubColor = isDark
            ? NSColor(white: 0.18, alpha: 0.95)
            : NSColor(white: 0.96, alpha: 0.95)
        context.addPath(hubPath)
        context.setFillColor(hubColor.cgColor)
        context.fillPath()

        // Specular highlight
        context.saveGState()
        context.addPath(hubPath)
        context.clip()
        let highlightColors = [
            NSColor.white.withAlphaComponent(0.2).cgColor,
            NSColor.white.withAlphaComponent(0.0).cgColor
        ]
        let highlightGradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: highlightColors as CFArray,
            locations: [0.0, 0.6]
        )!
        context.drawLinearGradient(
            highlightGradient,
            start: CGPoint(x: center.x, y: center.y + radius),
            end: CGPoint(x: center.x, y: center.y),
            options: []
        )
        context.restoreGState()

        // Subtle border
        context.addPath(hubPath)
        let borderColor = isDark
            ? NSColor.white.withAlphaComponent(0.15)
            : NSColor.black.withAlphaComponent(0.08)
        context.setStrokeColor(borderColor.cgColor)
        context.setLineWidth(0.5)
        context.strokePath()
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let dx = point.x - center.x
        let dy = point.y - center.y
        let radius = hypot(dx, dy)
        let outerRadius = min(bounds.width, bounds.height) * 0.44
        if radius < outerRadius * 0.25 || radius > outerRadius * 1.05 { return }
        if let direction = RadialDirection.from(x: dx, y: dy) {
            onSelect?(direction)
        }
    }

    private func drawSlotLabel(_ slot: RadialMenuSlot, at point: CGPoint, isSelected: Bool) {
        let textColor = isSelected ? NSColor.white : MashDeckDesign.Colors.textPrimary
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center

        if let imagePath = slot.imagePath, !imagePath.isEmpty, let image = NSImage(contentsOfFile: imagePath) {
            let imageRect = CGRect(x: point.x - 14, y: point.y - 2, width: 28, height: 28)
            image.draw(in: imageRect)
        }

        let icon = slot.icon.trimmingCharacters(in: .whitespacesAndNewlines)
        if !icon.isEmpty {
            let iconAttributes: [NSAttributedString.Key: Any] = [
                .font: MashDeckDesign.Typography.icon(size: 18),
                .foregroundColor: textColor,
                .paragraphStyle: paragraph
            ]
            let iconRect = CGRect(x: point.x - 22, y: point.y - 4, width: 44, height: 22)
            icon.draw(in: iconRect, withAttributes: iconAttributes)
        }

        let labelAttributes: [NSAttributedString.Key: Any] = [
            .font: MashDeckDesign.Typography.caption(size: 10),
            .foregroundColor: textColor.withAlphaComponent(0.9),
            .paragraphStyle: paragraph
        ]
        let label = slot.displayLabel
        let labelRect = CGRect(x: point.x - 40, y: point.y - 22, width: 80, height: 18)
        label.draw(in: labelRect, withAttributes: labelAttributes)
    }
}

private enum MappingKind: String {
    case combo
    case spaceLeft
    case spaceRight
    case windowCycle
    case toggleEnabled
    case radialMenu
    case hotCommandsMenu
    case notificationBrowser
    case command
    case insertText
    case mouseMove
    case primaryClick
    case secondaryClick
    case toggleProfile
    case cyclePointerSensitivity
    case scrollY
    case none

    var title: String {
        switch self {
        case .combo:
            return "Key Combo"
        case .spaceLeft:
            return "Space Left"
        case .spaceRight:
            return "Space Right"
        case .windowCycle:
            return "Window Cycle"
        case .toggleEnabled:
            return "Toggle Enable"
        case .radialMenu:
            return "Radial Menu"
        case .hotCommandsMenu:
            return "Hot Commands"
        case .notificationBrowser:
            return "Notification Browser"
        case .command:
            return "Shell Command"
        case .insertText:
            return "Insert Text"
        case .mouseMove:
            return "Move Pointer"
        case .primaryClick:
            return "Primary Click"
        case .secondaryClick:
            return "Secondary Click"
        case .toggleProfile:
            return "Switch Profile"
        case .cyclePointerSensitivity:
            return "Cycle Pointer Sensitivity"
        case .scrollY:
            return "Scroll"
        case .none:
            return "None"
        }
    }

    var icon: String {
        switch self {
        case .combo: return ""
        case .spaceLeft: return ""
        case .spaceRight: return ""
        case .windowCycle: return ""
        case .toggleEnabled: return ""
        case .radialMenu: return ""
        case .hotCommandsMenu: return ""
        case .notificationBrowser: return ""
        case .command: return ""
        case .insertText: return ""
        case .mouseMove: return ""
        case .primaryClick: return ""
        case .secondaryClick: return ""
        case .toggleProfile: return ""
        case .cyclePointerSensitivity: return ""
        case .scrollY: return ""
        case .none: return ""
        }
    }
}

final class MappingsViewController: NSViewController, NSTextFieldDelegate {
    private let store: MappingStore
    private let radialStore: RadialMenuStore
    private let hotStore: HotCommandStore
    private var rowControls: [ControlInput: RowControls] = [:]
    private var actionPopupMap: [NSPopUpButton: ControlInput] = [:]
    private var keyFieldMap: [NSTextField: ControlInput] = [:]
    private var commandFieldMap: [NSTextField: ControlInput] = [:]
    private var modifierButtonMap: [NSButton: (input: ControlInput, modifier: KeyModifier)] = [:]
    private var pendingActions: [ControlInput: MappingAction] = [:]
    private var radialPendingActions: [RadialDirection: MappingAction] = [:]
    private var radialPendingLabels: [RadialDirection: String] = [:]
    private var radialPendingIcons: [RadialDirection: String] = [:]
    private var radialPendingColors: [RadialDirection: NSColor] = [:]
    private var radialPendingImagePaths: [RadialDirection: String] = [:]
    private var hotPendingItems: [HotCommandItem] = []
    private var saveButton: GlowButton?
    private weak var tabViewController: NSTabViewController?
    private weak var radialStack: NSStackView?
    private weak var hotStack: NSStackView?
    private var radialEditorControls: RowControls?
    private var radialLabelField: NSTextField?
    private var radialIconField: NSTextField?
    private var radialColorWell: NSColorWell?
    private var radialImageView: NSImageView?
    private var radialPreview: RadialConfigPreview?
    private var selectedRadialDirection: RadialDirection = .north
    private weak var hotListStack: NSStackView?
    private weak var hotListScrollView: NSScrollView?
    private var hotRowControls: [HotRowControls] = []
    private var hotActionPopupMap: [NSPopUpButton: Int] = [:]
    private var hotKeyFieldMap: [NSTextField: Int] = [:]
    private var hotCommandFieldMap: [NSTextField: Int] = [:]
    private var hotLabelFieldMap: [NSTextField: Int] = [:]
    private var hotModifierButtonMap: [NSButton: (index: Int, modifier: KeyModifier)] = [:]
    private var hotRemoveButtonMap: [NSButton: Int] = [:]

    private struct RowControls {
        let actionPopup: NSPopUpButton
        let keyField: NSTextField
        let modifierButtons: [KeyModifier: NSButton]
        let comboStack: NSStackView
        let commandField: NSTextField
        let commandStack: NSStackView
    }

    private struct HotRowControls {
        let container: CardView
        let labelField: NSTextField
        let actionPopup: NSPopUpButton
        let keyField: NSTextField
        let modifierButtons: [KeyModifier: NSButton]
        let comboStack: NSStackView
        let commandField: NSTextField
        let commandStack: NSStackView
        let removeButton: NSButton
    }

    init(store: MappingStore) {
        self.store = store
        self.radialStore = RadialMenuStore()
        self.hotStore = HotCommandStore()
        super.init(nibName: nil, bundle: nil)
        self.pendingActions = ControlInput.allCases.reduce(into: [:]) { result, input in
            result[input] = store.action(for: input)
        }
        self.radialPendingActions = RadialDirection.allCases.reduce(into: [:]) { result, direction in
            result[direction] = radialStore.action(for: direction)
        }
        self.radialPendingLabels = RadialDirection.allCases.reduce(into: [:]) { result, direction in
            result[direction] = radialStore.label(for: direction)
        }
        self.radialPendingIcons = RadialDirection.allCases.reduce(into: [:]) { result, direction in
            result[direction] = radialStore.icon(for: direction)
        }
        self.radialPendingColors = RadialDirection.allCases.reduce(into: [:]) { result, direction in
            result[direction] = radialStore.color(for: direction) ?? NSColor.systemTeal
        }
        self.radialPendingImagePaths = RadialDirection.allCases.reduce(into: [:]) { result, direction in
            result[direction] = radialStore.imagePath(for: direction) ?? ""
        }
        self.hotPendingItems = hotStore.items()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        // Use NSVisualEffectView as the base for true Liquid Glass blur
        let glassContainer = NSVisualEffectView()
        glassContainer.material = .sidebar
        glassContainer.blendingMode = .behindWindow
        glassContainer.state = .active
        glassContainer.wantsLayer = true
        glassContainer.translatesAutoresizingMaskIntoConstraints = false

        // Header
        let headerView = buildHeader()
        headerView.translatesAutoresizingMaskIntoConstraints = false

        // Tab view
        let tabViewController = NSTabViewController()
        tabViewController.tabStyle = .segmentedControlOnTop
        self.tabViewController = tabViewController

        // Controller tab
        let controllerStack = buildControllerTab()
        let controllerViewController = MappingsTabViewController(title: "Controller", stack: controllerStack)
        tabViewController.addChild(controllerViewController)

        // Radial tab
        let radialStack = buildRadialTab()
        self.radialStack = radialStack
        let radialViewController = MappingsTabViewController(title: "Radial Menu", stack: radialStack)
        tabViewController.addChild(radialViewController)

        // Hot commands tab
        let hotStack = buildHotCommandsTab()
        self.hotStack = hotStack
        let hotViewController = MappingsTabViewController(title: "Hot Commands", stack: hotStack, scrollBehavior: .locked)
        tabViewController.addChild(hotViewController)

        // Footer
        let footerView = buildFooter()
        footerView.translatesAutoresizingMaskIntoConstraints = false

        addChild(tabViewController)
        let tabView = tabViewController.view
        tabView.translatesAutoresizingMaskIntoConstraints = false

        // Style the segmented control
        if let segmentedControl = tabViewController.tabView.subviews.first(where: { $0 is NSSegmentedControl }) as? NSSegmentedControl {
            segmentedControl.segmentStyle = .capsule
        }

        glassContainer.addSubview(headerView)
        glassContainer.addSubview(tabView)
        glassContainer.addSubview(footerView)

        NSLayoutConstraint.activate([
            headerView.topAnchor.constraint(equalTo: glassContainer.topAnchor),
            headerView.leadingAnchor.constraint(equalTo: glassContainer.leadingAnchor),
            headerView.trailingAnchor.constraint(equalTo: glassContainer.trailingAnchor),
            headerView.heightAnchor.constraint(equalToConstant: 80),

            tabView.topAnchor.constraint(equalTo: headerView.bottomAnchor, constant: MashDeckDesign.Spacing.md),
            tabView.leadingAnchor.constraint(equalTo: glassContainer.leadingAnchor, constant: MashDeckDesign.Spacing.xl),
            tabView.trailingAnchor.constraint(equalTo: glassContainer.trailingAnchor, constant: -MashDeckDesign.Spacing.xl),
            tabView.bottomAnchor.constraint(equalTo: footerView.topAnchor, constant: -MashDeckDesign.Spacing.md),

            footerView.leadingAnchor.constraint(equalTo: glassContainer.leadingAnchor, constant: MashDeckDesign.Spacing.xl),
            footerView.trailingAnchor.constraint(equalTo: glassContainer.trailingAnchor, constant: -MashDeckDesign.Spacing.xl),
            footerView.bottomAnchor.constraint(equalTo: glassContainer.bottomAnchor, constant: -MashDeckDesign.Spacing.lg),
            footerView.heightAnchor.constraint(equalToConstant: 52)
        ])

        self.view = glassContainer

        selectRadialDirection(selectedRadialDirection)
        refreshRadialPreview()
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        updateHotCommandsScrollLayout()
    }

    private func buildHeader() -> NSView {
        // Glass header with subtle material
        let header = NSVisualEffectView()
        header.material = .headerView
        header.blendingMode = .withinWindow
        header.state = .active
        header.wantsLayer = true

        let titleLabel = NSTextField(labelWithString: "MashDeck Configuration")
        titleLabel.font = MashDeckDesign.Typography.display(size: 22)
        titleLabel.textColor = MashDeckDesign.Colors.textPrimary
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let subtitleLabel = NSTextField(labelWithString: "Map controller inputs to keyboard shortcuts and actions")
        subtitleLabel.font = MashDeckDesign.Typography.body(size: 13)
        subtitleLabel.textColor = MashDeckDesign.Colors.textSecondary
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        header.addSubview(titleLabel)
        header.addSubview(subtitleLabel)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: MashDeckDesign.Spacing.xl),
            titleLabel.topAnchor.constraint(equalTo: header.topAnchor, constant: MashDeckDesign.Spacing.xxl),

            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: MashDeckDesign.Spacing.xs)
        ])

        return header
    }

    private func buildControllerTab() -> NSStackView {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.spacing = MashDeckDesign.Spacing.sm
        stack.translatesAutoresizingMaskIntoConstraints = false

        for input in ControlInput.allCases {
            let row = makeRow(for: input)
            stack.addArrangedSubview(row)
        }

        return stack
    }

    private func buildRadialTab() -> NSStackView {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.spacing = MashDeckDesign.Spacing.lg
        stack.translatesAutoresizingMaskIntoConstraints = false

        let preview = RadialConfigPreview(frame: NSRect(x: 0, y: 0, width: 320, height: 320))
        preview.translatesAutoresizingMaskIntoConstraints = false
        preview.onSelect = { [weak self] direction in
            self?.selectRadialDirection(direction)
        }
        self.radialPreview = preview

        let previewContainer = NSView()
        previewContainer.translatesAutoresizingMaskIntoConstraints = false
        previewContainer.addSubview(preview)

        NSLayoutConstraint.activate([
            preview.topAnchor.constraint(equalTo: previewContainer.topAnchor),
            preview.leadingAnchor.constraint(equalTo: previewContainer.leadingAnchor),
            preview.trailingAnchor.constraint(equalTo: previewContainer.trailingAnchor),
            preview.bottomAnchor.constraint(equalTo: previewContainer.bottomAnchor),
            preview.heightAnchor.constraint(equalToConstant: 320),
            preview.widthAnchor.constraint(equalToConstant: 320)
        ])

        let editorStack = makeRadialEditorStack()

        let contentStack = NSStackView(views: [previewContainer, editorStack])
        contentStack.orientation = .horizontal
        contentStack.spacing = MashDeckDesign.Spacing.xxl
        contentStack.alignment = .top
        contentStack.distribution = .fill

        stack.addArrangedSubview(contentStack)

        return stack
    }

    private func buildHotCommandsTab() -> NSStackView {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.spacing = MashDeckDesign.Spacing.lg
        stack.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = NSTextField(labelWithString: "Hot Commands")
        titleLabel.font = MashDeckDesign.Typography.title(size: 14)
        titleLabel.textColor = MashDeckDesign.Colors.textPrimary

        let addButton = GlowButton(frame: .zero)
        addButton.title = "Add Command"
        addButton.buttonStyle = .secondary
        addButton.target = self
        addButton.action = #selector(addHotCommand)
        addButton.translatesAutoresizingMaskIntoConstraints = false
        addButton.widthAnchor.constraint(equalToConstant: 140).isActive = true
        addButton.heightAnchor.constraint(equalToConstant: 32).isActive = true

        let headerStack = NSStackView(views: [titleLabel, addButton])
        headerStack.orientation = .horizontal
        headerStack.distribution = .equalSpacing
        headerStack.alignment = .centerY

        let listStack = NSStackView()
        listStack.orientation = .vertical
        listStack.spacing = MashDeckDesign.Spacing.md
        listStack.alignment = .leading
        listStack.translatesAutoresizingMaskIntoConstraints = true
        self.hotListStack = listStack

        let scrollView = NSScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.setContentHuggingPriority(.defaultLow, for: .vertical)
        scrollView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        scrollView.drawsBackground = false
        scrollView.documentView = listStack
        self.hotListScrollView = scrollView

        stack.addArrangedSubview(headerStack)
        stack.addArrangedSubview(scrollView)

        rebuildHotCommandsList()

        return stack
    }

    private func buildFooter() -> NSView {
        // Glass footer with subtle top border
        let footer = NSVisualEffectView()
        footer.material = .headerView
        footer.blendingMode = .withinWindow
        footer.state = .active
        footer.wantsLayer = true
        footer.layer?.borderWidth = 0

        // Add subtle top separator
        let separator = NSBox()
        separator.boxType = .separator
        separator.translatesAutoresizingMaskIntoConstraints = false
        footer.addSubview(separator)
        NSLayoutConstraint.activate([
            separator.topAnchor.constraint(equalTo: footer.topAnchor),
            separator.leadingAnchor.constraint(equalTo: footer.leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: footer.trailingAnchor)
        ])

        let resetButton = GlowButton(frame: .zero)
        resetButton.title = "Reset to Defaults"
        resetButton.buttonStyle = .ghost
        resetButton.target = self
        resetButton.action = #selector(resetDefaults)
        resetButton.translatesAutoresizingMaskIntoConstraints = false

        let exportButton = GlowButton(frame: .zero)
        exportButton.title = "Export"
        exportButton.buttonStyle = .secondary
        exportButton.target = self
        exportButton.action = #selector(exportMappings)
        exportButton.translatesAutoresizingMaskIntoConstraints = false

        let importButton = GlowButton(frame: .zero)
        importButton.title = "Import"
        importButton.buttonStyle = .secondary
        importButton.target = self
        importButton.action = #selector(importMappings)
        importButton.translatesAutoresizingMaskIntoConstraints = false

        let saveButton = GlowButton(frame: .zero)
        saveButton.title = "Save Changes"
        saveButton.buttonStyle = .primary
        saveButton.target = self
        saveButton.action = #selector(saveMappings)
        saveButton.isEnabled = false
        saveButton.translatesAutoresizingMaskIntoConstraints = false
        self.saveButton = saveButton

        let leftStack = NSStackView(views: [resetButton])
        leftStack.orientation = .horizontal
        leftStack.spacing = MashDeckDesign.Spacing.sm
        leftStack.translatesAutoresizingMaskIntoConstraints = false

        let rightStack = NSStackView(views: [importButton, exportButton, saveButton])
        rightStack.orientation = .horizontal
        rightStack.spacing = MashDeckDesign.Spacing.sm
        rightStack.translatesAutoresizingMaskIntoConstraints = false

        footer.addSubview(leftStack)
        footer.addSubview(rightStack)

        NSLayoutConstraint.activate([
            leftStack.leadingAnchor.constraint(equalTo: footer.leadingAnchor),
            leftStack.centerYAnchor.constraint(equalTo: footer.centerYAnchor),

            rightStack.trailingAnchor.constraint(equalTo: footer.trailingAnchor),
            rightStack.centerYAnchor.constraint(equalTo: footer.centerYAnchor),

            resetButton.widthAnchor.constraint(equalToConstant: 140),
            resetButton.heightAnchor.constraint(equalToConstant: 36),

            importButton.widthAnchor.constraint(equalToConstant: 100),
            importButton.heightAnchor.constraint(equalToConstant: 36),

            exportButton.widthAnchor.constraint(equalToConstant: 100),
            exportButton.heightAnchor.constraint(equalToConstant: 36),

            saveButton.widthAnchor.constraint(equalToConstant: 140),
            saveButton.heightAnchor.constraint(equalToConstant: 36)
        ])

        return footer
    }

    @objc private func addHotCommand() {
        hotPendingItems.append(HotCommandItem(label: "", action: .command("")))
        rebuildHotCommandsList()
        updateSaveState()
    }

    @objc private func removeHotCommand(_ sender: NSButton) {
        guard let index = hotRemoveButtonMap[sender], hotPendingItems.indices.contains(index) else { return }
        hotPendingItems.remove(at: index)
        rebuildHotCommandsList()
        updateSaveState()
    }

    private func rebuildHotCommandsList() {
        guard let hotListStack else { return }
        hotListStack.arrangedSubviews.forEach { view in
            hotListStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        hotRowControls.removeAll()
        hotActionPopupMap.removeAll()
        hotKeyFieldMap.removeAll()
        hotCommandFieldMap.removeAll()
        hotLabelFieldMap.removeAll()
        hotModifierButtonMap.removeAll()
        hotRemoveButtonMap.removeAll()

        if hotPendingItems.isEmpty {
            let emptyLabel = NSTextField(labelWithString: "No hot commands yet. Add one to get started.")
            emptyLabel.font = MashDeckDesign.Typography.caption(size: 11)
            emptyLabel.textColor = MashDeckDesign.Colors.textMuted
            hotListStack.addArrangedSubview(emptyLabel)
            return
        }

        for (index, item) in hotPendingItems.enumerated() {
            let controls = makeHotCommandRow(for: item, index: index)
            hotRowControls.append(controls)
            hotListStack.addArrangedSubview(controls.container)
        }

        updateHotCommandsScrollLayout()
    }

    private func updateHotCommandsScrollLayout() {
        guard let hotListScrollView, let hotListStack else { return }
        hotListStack.layoutSubtreeIfNeeded()
        let contentSize = hotListScrollView.contentSize
        let fittingHeight = hotListStack.fittingSize.height
        let height = max(contentSize.height, fittingHeight)
        hotListStack.frame = NSRect(x: 0, y: 0, width: contentSize.width, height: height)
    }

    private func makeHotCommandRow(for item: HotCommandItem, index: Int) -> HotRowControls {
        let card = CardView()
        card.translatesAutoresizingMaskIntoConstraints = false

        let labelField = StyledTextField()
        labelField.placeholderString = "Label (optional)"
        labelField.translatesAutoresizingMaskIntoConstraints = false
        labelField.widthAnchor.constraint(equalToConstant: 160).isActive = true
        labelField.delegate = self
        labelField.stringValue = item.label
        hotLabelFieldMap[labelField] = index

        let actionPopup = NSPopUpButton()
        actionPopup.translatesAutoresizingMaskIntoConstraints = false
        actionPopup.font = MashDeckDesign.Typography.body(size: 13)
        actionPopup.controlSize = .regular
        allowedKindsForHot().forEach { kind in
            let item = NSMenuItem(title: kind.title, action: nil, keyEquivalent: "")
            item.representedObject = kind.rawValue
            actionPopup.menu?.addItem(item)
        }
        actionPopup.target = self
        actionPopup.action = #selector(hotActionPopupChanged(_:))
        hotActionPopupMap[actionPopup] = index

        let removeButton = GlowButton(frame: .zero)
        removeButton.title = "Remove"
        removeButton.buttonStyle = .ghost
        removeButton.target = self
        removeButton.action = #selector(removeHotCommand(_:))
        removeButton.translatesAutoresizingMaskIntoConstraints = false
        removeButton.widthAnchor.constraint(equalToConstant: 90).isActive = true
        removeButton.heightAnchor.constraint(equalToConstant: 28).isActive = true
        hotRemoveButtonMap[removeButton] = index

        let topRow = NSStackView(views: [labelField, actionPopup, removeButton])
        topRow.orientation = .horizontal
        topRow.spacing = MashDeckDesign.Spacing.md
        topRow.alignment = .centerY

        let keyField = StyledTextField()
        keyField.placeholderString = "Key"
        keyField.translatesAutoresizingMaskIntoConstraints = false
        keyField.widthAnchor.constraint(equalToConstant: 120).isActive = true
        keyField.delegate = self
        hotKeyFieldMap[keyField] = index

        var modifierButtons: [KeyModifier: NSButton] = [:]
        let modifierStack = NSStackView()
        modifierStack.orientation = .horizontal
        modifierStack.spacing = MashDeckDesign.Spacing.sm
        for modifier in KeyModifier.displayOrder {
            let button = NSButton(checkboxWithTitle: modifier.displayName, target: self, action: #selector(hotModifierChanged(_:)))
            button.font = MashDeckDesign.Typography.caption(size: 11)
            button.contentTintColor = MashDeckDesign.Colors.textSecondary
            modifierButtons[modifier] = button
            modifierStack.addArrangedSubview(button)
            hotModifierButtonMap[button] = (index: index, modifier: modifier)
        }

        let comboStack = NSStackView(views: [modifierStack, keyField])
        comboStack.orientation = .horizontal
        comboStack.spacing = MashDeckDesign.Spacing.md
        comboStack.alignment = .centerY

        let commandField = StyledTextField()
        commandField.placeholderString = "Shell command"
        commandField.translatesAutoresizingMaskIntoConstraints = false
        commandField.widthAnchor.constraint(greaterThanOrEqualToConstant: 260).isActive = true
        commandField.delegate = self
        hotCommandFieldMap[commandField] = index

        let commandStack = NSStackView(views: [commandField])
        commandStack.orientation = .horizontal
        commandStack.alignment = .centerY

        let contentStack = NSStackView(views: [topRow, comboStack, commandStack])
        contentStack.orientation = .vertical
        contentStack.spacing = MashDeckDesign.Spacing.sm
        contentStack.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(contentStack)
        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: card.topAnchor, constant: MashDeckDesign.Spacing.sm),
            contentStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: MashDeckDesign.Spacing.md),
            contentStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -MashDeckDesign.Spacing.md),
            contentStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -MashDeckDesign.Spacing.sm)
        ])

        let controls = HotRowControls(
            container: card,
            labelField: labelField,
            actionPopup: actionPopup,
            keyField: keyField,
            modifierButtons: modifierButtons,
            comboStack: comboStack,
            commandField: commandField,
            commandStack: commandStack,
            removeButton: removeButton
        )
        applyHotAction(item.action, to: controls)
        return controls
    }

    private func updateHotComboFromControls(index: Int) {
        guard hotPendingItems.indices.contains(index) else { return }
        let controls = hotRowControls[index]
        guard let rawKind = controls.actionPopup.selectedItem?.representedObject as? String, MappingKind(rawValue: rawKind) == .combo else { return }
        let normalizedKey = KeyCombo.normalizeKey(controls.keyField.stringValue)
        guard KeyCombo.isValidKeyToken(normalizedKey) else {
            controls.keyField.textColor = MashDeckDesign.Colors.error
            return
        }
        controls.keyField.textColor = MashDeckDesign.Colors.textPrimary
        let combo = comboFromControls(keyField: controls.keyField, modifierButtons: controls.modifierButtons, fallbackKey: nil)
        hotPendingItems[index].action = .combo(combo)
        updateSaveState()
    }

    private func updateHotCommandFromControls(index: Int) {
        guard hotPendingItems.indices.contains(index) else { return }
        let controls = hotRowControls[index]
        guard let rawKind = controls.actionPopup.selectedItem?.representedObject as? String,
              let kind = MappingKind(rawValue: rawKind),
              kind == .command || kind == .insertText else { return }
        let text = controls.commandField.stringValue
        hotPendingItems[index].action = kind == .insertText ? .insertText(text) : .command(text)
        updateSaveState()
    }

    private func updateHotLabelFromControls(index: Int) {
        guard hotPendingItems.indices.contains(index) else { return }
        let controls = hotRowControls[index]
        hotPendingItems[index].label = controls.labelField.stringValue
        updateSaveState()
    }

    func selectTab(identifier: String) {
        guard let tabViewController else { return }
        if let index = tabViewController.tabViewItems.firstIndex(where: { $0.label.lowercased() == identifier.lowercased() || ($0.identifier as? String) == identifier }) {
            tabViewController.selectedTabViewItemIndex = index
        }
    }

    private func makeRow(for input: ControlInput) -> NSView {
        let card = CardView()
        card.translatesAutoresizingMaskIntoConstraints = false

        let label = NSTextField(labelWithString: input.label)
        label.font = MashDeckDesign.Typography.title(size: 14)
        label.textColor = MashDeckDesign.Colors.textPrimary
        label.translatesAutoresizingMaskIntoConstraints = false
        label.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        label.widthAnchor.constraint(equalToConstant: 130).isActive = true

        let actionPopup = NSPopUpButton()
        actionPopup.translatesAutoresizingMaskIntoConstraints = false
        actionPopup.font = MashDeckDesign.Typography.body(size: 13)
        actionPopup.controlSize = .regular
        let kinds = allowedKinds(for: input)
        kinds.forEach { kind in
            let item = NSMenuItem(title: kind.title, action: nil, keyEquivalent: "")
            item.representedObject = kind.rawValue
            actionPopup.menu?.addItem(item)
        }
        actionPopup.target = self
        actionPopup.action = #selector(actionPopupChanged(_:))
        actionPopupMap[actionPopup] = input

        let keyField = StyledTextField()
        keyField.placeholderString = "Key"
        keyField.translatesAutoresizingMaskIntoConstraints = false
        keyField.widthAnchor.constraint(equalToConstant: 120).isActive = true
        keyField.delegate = self
        keyFieldMap[keyField] = input

        var modifierButtons: [KeyModifier: NSButton] = [:]
        let modifierStack = NSStackView()
        modifierStack.orientation = .horizontal
        modifierStack.spacing = MashDeckDesign.Spacing.sm
        modifierStack.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        for modifier in KeyModifier.displayOrder {
            let button = NSButton(checkboxWithTitle: modifier.displayName, target: self, action: #selector(modifierChanged(_:)))
            button.font = MashDeckDesign.Typography.caption(size: 11)
            button.contentTintColor = MashDeckDesign.Colors.textSecondary
            modifierButtons[modifier] = button
            modifierButtonMap[button] = (input: input, modifier: modifier)
            modifierStack.addArrangedSubview(button)
        }

        let comboStack = NSStackView(views: [modifierStack, keyField])
        comboStack.orientation = .horizontal
        comboStack.spacing = MashDeckDesign.Spacing.md
        comboStack.alignment = .centerY

        let commandField = StyledTextField()
        commandField.placeholderString = "Shell command"
        commandField.translatesAutoresizingMaskIntoConstraints = false
        commandField.widthAnchor.constraint(greaterThanOrEqualToConstant: 280).isActive = true
        commandField.delegate = self
        commandFieldMap[commandField] = input

        let commandStack = NSStackView(views: [commandField])
        commandStack.orientation = .horizontal
        commandStack.alignment = .centerY

        card.addSubview(label)
        card.addSubview(actionPopup)
        card.addSubview(comboStack)
        card.addSubview(commandStack)

        comboStack.translatesAutoresizingMaskIntoConstraints = false
        commandStack.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            card.heightAnchor.constraint(equalToConstant: 56),

            label.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: MashDeckDesign.Spacing.lg),
            label.centerYAnchor.constraint(equalTo: card.centerYAnchor),

            actionPopup.leadingAnchor.constraint(equalTo: label.trailingAnchor, constant: MashDeckDesign.Spacing.md),
            actionPopup.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            actionPopup.widthAnchor.constraint(equalToConstant: 140),

            comboStack.leadingAnchor.constraint(equalTo: actionPopup.trailingAnchor, constant: MashDeckDesign.Spacing.lg),
            comboStack.centerYAnchor.constraint(equalTo: card.centerYAnchor),

            commandStack.leadingAnchor.constraint(equalTo: actionPopup.trailingAnchor, constant: MashDeckDesign.Spacing.lg),
            commandStack.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            commandStack.trailingAnchor.constraint(lessThanOrEqualTo: card.trailingAnchor, constant: -MashDeckDesign.Spacing.lg)
        ])

        let controls = RowControls(
            actionPopup: actionPopup,
            keyField: keyField,
            modifierButtons: modifierButtons,
            comboStack: comboStack,
            commandField: commandField,
            commandStack: commandStack
        )
        rowControls[input] = controls

        applyAction(pendingActions[input] ?? store.action(for: input), to: controls, input: input)
        return card
    }

    private func makeRadialEditorStack() -> NSStackView {
        let editorCard = CardView()
        editorCard.translatesAutoresizingMaskIntoConstraints = false

        let sectionHeader = SectionHeader(title: "Edit Direction")
        sectionHeader.translatesAutoresizingMaskIntoConstraints = false

        let actionPopup = NSPopUpButton()
        actionPopup.translatesAutoresizingMaskIntoConstraints = false
        actionPopup.font = MashDeckDesign.Typography.body(size: 13)
        actionPopup.controlSize = .regular
        let kinds = allowedKindsForRadial()
        kinds.forEach { kind in
            let item = NSMenuItem(title: kind.title, action: nil, keyEquivalent: "")
            item.representedObject = kind.rawValue
            actionPopup.menu?.addItem(item)
        }
        actionPopup.target = self
        actionPopup.action = #selector(radialActionPopupChanged(_:))

        let keyField = StyledTextField()
        keyField.placeholderString = "Key"
        keyField.translatesAutoresizingMaskIntoConstraints = false
        keyField.widthAnchor.constraint(equalToConstant: 100).isActive = true
        keyField.delegate = self

        var modifierButtons: [KeyModifier: NSButton] = [:]
        let modifierStack = NSStackView()
        modifierStack.orientation = .horizontal
        modifierStack.spacing = MashDeckDesign.Spacing.sm
        for modifier in KeyModifier.displayOrder {
            let button = NSButton(checkboxWithTitle: modifier.displayName, target: self, action: #selector(radialModifierChanged(_:)))
            button.font = MashDeckDesign.Typography.caption(size: 11)
            button.contentTintColor = MashDeckDesign.Colors.textSecondary
            modifierButtons[modifier] = button
            modifierStack.addArrangedSubview(button)
        }

        let comboStack = NSStackView(views: [modifierStack, keyField])
        comboStack.orientation = .horizontal
        comboStack.spacing = MashDeckDesign.Spacing.md
        comboStack.alignment = .centerY

        let commandField = StyledTextField()
        commandField.placeholderString = "Shell command"
        commandField.translatesAutoresizingMaskIntoConstraints = false
        commandField.widthAnchor.constraint(greaterThanOrEqualToConstant: 240).isActive = true
        commandField.delegate = self

        let commandStack = NSStackView(views: [commandField])
        commandStack.orientation = .horizontal
        commandStack.alignment = .centerY

        let labelField = StyledTextField()
        labelField.placeholderString = "Label"
        labelField.translatesAutoresizingMaskIntoConstraints = false
        labelField.widthAnchor.constraint(equalToConstant: 120).isActive = true
        labelField.delegate = self
        self.radialLabelField = labelField

        let iconField = StyledTextField()
        iconField.placeholderString = "Icon"
        iconField.translatesAutoresizingMaskIntoConstraints = false
        iconField.widthAnchor.constraint(equalToConstant: 60).isActive = true
        iconField.delegate = self
        self.radialIconField = iconField

        let colorWell = NSColorWell()
        colorWell.controlSize = .regular
        colorWell.target = self
        colorWell.action = #selector(radialColorChanged(_:))
        colorWell.translatesAutoresizingMaskIntoConstraints = false
        self.radialColorWell = colorWell

        let imageView = NSImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.wantsLayer = true
        imageView.layer?.cornerRadius = MashDeckDesign.Radius.sm
        imageView.layer?.backgroundColor = MashDeckDesign.Colors.backgroundTertiary.cgColor
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.widthAnchor.constraint(equalToConstant: 32).isActive = true
        imageView.heightAnchor.constraint(equalToConstant: 32).isActive = true
        self.radialImageView = imageView

        let imageButton = GlowButton(frame: .zero)
        imageButton.title = "Choose"
        imageButton.buttonStyle = .secondary
        imageButton.target = self
        imageButton.action = #selector(selectRadialImage)
        imageButton.translatesAutoresizingMaskIntoConstraints = false

        let clearButton = GlowButton(frame: .zero)
        clearButton.title = "Clear"
        clearButton.buttonStyle = .ghost
        clearButton.target = self
        clearButton.action = #selector(clearRadialImage)
        clearButton.translatesAutoresizingMaskIntoConstraints = false

        // Build layout
        let actionRow = buildEditorRow(label: "Action", control: actionPopup)
        let comboRow = buildEditorRow(label: "Key Combo", control: comboStack)
        let commandRow = buildEditorRow(label: "Command/Text", control: commandStack)
        let labelRow = buildEditorRow(label: "Label", control: labelField)

        let iconRow = NSStackView(views: [iconField, colorWell])
        iconRow.orientation = .horizontal
        iconRow.spacing = MashDeckDesign.Spacing.md
        iconRow.alignment = .centerY
        let iconRowFull = buildEditorRow(label: "Icon & Color", control: iconRow)

        let imageRow = NSStackView(views: [imageView, imageButton, clearButton])
        imageRow.orientation = .horizontal
        imageRow.spacing = MashDeckDesign.Spacing.sm
        imageRow.alignment = .centerY
        let imageRowFull = buildEditorRow(label: "Image", control: imageRow)

        let controlsStack = NSStackView(views: [sectionHeader, actionRow, comboRow, commandRow, labelRow, iconRowFull, imageRowFull])
        controlsStack.orientation = .vertical
        controlsStack.spacing = MashDeckDesign.Spacing.md
        controlsStack.alignment = .leading
        controlsStack.translatesAutoresizingMaskIntoConstraints = false

        editorCard.addSubview(controlsStack)

        NSLayoutConstraint.activate([
            editorCard.widthAnchor.constraint(greaterThanOrEqualToConstant: 380),
            controlsStack.topAnchor.constraint(equalTo: editorCard.topAnchor, constant: MashDeckDesign.Spacing.lg),
            controlsStack.leadingAnchor.constraint(equalTo: editorCard.leadingAnchor, constant: MashDeckDesign.Spacing.lg),
            controlsStack.trailingAnchor.constraint(equalTo: editorCard.trailingAnchor, constant: -MashDeckDesign.Spacing.lg),
            controlsStack.bottomAnchor.constraint(equalTo: editorCard.bottomAnchor, constant: -MashDeckDesign.Spacing.lg)
        ])

        radialEditorControls = RowControls(
            actionPopup: actionPopup,
            keyField: keyField,
            modifierButtons: modifierButtons,
            comboStack: comboStack,
            commandField: commandField,
            commandStack: commandStack
        )

        let outerStack = NSStackView(views: [editorCard])
        outerStack.orientation = .vertical
        outerStack.spacing = MashDeckDesign.Spacing.md

        let helper = NSTextField(labelWithString: "Click a wedge to edit its configuration")
        helper.font = MashDeckDesign.Typography.caption(size: 11)
        helper.textColor = MashDeckDesign.Colors.textMuted
        helper.translatesAutoresizingMaskIntoConstraints = false
        outerStack.addArrangedSubview(helper)

        return outerStack
    }

    private func buildEditorRow(label: String, control: NSView) -> NSStackView {
        let labelField = NSTextField(labelWithString: label)
        labelField.font = MashDeckDesign.Typography.caption(size: 11)
        labelField.textColor = MashDeckDesign.Colors.textSecondary
        labelField.translatesAutoresizingMaskIntoConstraints = false
        labelField.widthAnchor.constraint(equalToConstant: 80).isActive = true

        let row = NSStackView(views: [labelField, control])
        row.orientation = .horizontal
        row.spacing = MashDeckDesign.Spacing.md
        row.alignment = .centerY
        return row
    }

    private func allowedKinds(for input: ControlInput) -> [MappingKind] {
        if input == .leftStickY || input == .rightStickY {
            return [.mouseMove, .scrollY, .none]
        }
        return [.combo, .command, .insertText, .primaryClick, .secondaryClick, .toggleProfile, .cyclePointerSensitivity, .spaceLeft, .spaceRight, .windowCycle, .toggleEnabled, .radialMenu, .hotCommandsMenu, .notificationBrowser, .none]
    }

    private func allowedKindsForRadial() -> [MappingKind] {
        [.combo, .command, .insertText, .spaceLeft, .spaceRight, .windowCycle, .toggleEnabled, .none]
    }

    private func allowedKindsForHot() -> [MappingKind] {
        [.combo, .command, .insertText, .spaceLeft, .spaceRight, .windowCycle, .toggleEnabled, .none]
    }

    private func kind(for action: MappingAction, input: ControlInput) -> MappingKind {
        switch action {
        case .combo:
            return allowedKinds(for: input).contains(.combo) ? .combo : .none
        case .spaceLeft:
            return allowedKinds(for: input).contains(.spaceLeft) ? .spaceLeft : .none
        case .spaceRight:
            return allowedKinds(for: input).contains(.spaceRight) ? .spaceRight : .none
        case .windowCycle:
            return allowedKinds(for: input).contains(.windowCycle) ? .windowCycle : .none
        case .toggleEnabled:
            return allowedKinds(for: input).contains(.toggleEnabled) ? .toggleEnabled : .none
        case .radialMenu:
            return allowedKinds(for: input).contains(.radialMenu) ? .radialMenu : .none
        case .hotCommandsMenu:
            return allowedKinds(for: input).contains(.hotCommandsMenu) ? .hotCommandsMenu : .none
        case .notificationBrowser:
            return allowedKinds(for: input).contains(.notificationBrowser) ? .notificationBrowser : .none
        case .command:
            return allowedKinds(for: input).contains(.command) ? .command : .none
        case .insertText:
            return allowedKinds(for: input).contains(.insertText) ? .insertText : .none
        case .mouseMove:
            return allowedKinds(for: input).contains(.mouseMove) ? .mouseMove : .none
        case .primaryClick:
            return allowedKinds(for: input).contains(.primaryClick) ? .primaryClick : .none
        case .secondaryClick:
            return allowedKinds(for: input).contains(.secondaryClick) ? .secondaryClick : .none
        case .toggleProfile:
            return allowedKinds(for: input).contains(.toggleProfile) ? .toggleProfile : .none
        case .cyclePointerSensitivity:
            return allowedKinds(for: input).contains(.cyclePointerSensitivity) ? .cyclePointerSensitivity : .none
        case .scrollY:
            return .scrollY
        case .none:
            return .none
        }
    }

    private func kindForRadial(action: MappingAction) -> MappingKind {
        switch action {
        case .combo:
            return .combo
        case .spaceLeft:
            return .spaceLeft
        case .spaceRight:
            return .spaceRight
        case .windowCycle:
            return .windowCycle
        case .toggleEnabled:
            return .toggleEnabled
        case .radialMenu, .hotCommandsMenu, .notificationBrowser, .mouseMove, .primaryClick, .secondaryClick, .toggleProfile, .cyclePointerSensitivity, .scrollY:
            return .none
        case .command:
            return .command
        case .insertText:
            return .insertText
        case .none:
            return .none
        }
    }

    private func kindForHot(action: MappingAction) -> MappingKind {
        switch action {
        case .combo:
            return .combo
        case .spaceLeft:
            return .spaceLeft
        case .spaceRight:
            return .spaceRight
        case .windowCycle:
            return .windowCycle
        case .toggleEnabled:
            return .toggleEnabled
        case .radialMenu, .hotCommandsMenu, .notificationBrowser, .mouseMove, .primaryClick, .secondaryClick, .toggleProfile, .cyclePointerSensitivity, .scrollY:
            return .none
        case .command:
            return .command
        case .insertText:
            return .insertText
        case .none:
            return .none
        }
    }

    private func applyAction(_ action: MappingAction, to controls: RowControls, input: ControlInput) {
        let selectedKind = kind(for: action, input: input)
        if let item = controls.actionPopup.itemArray.first(where: { ($0.representedObject as? String) == selectedKind.rawValue }),
           let index = controls.actionPopup.itemArray.firstIndex(of: item) {
            controls.actionPopup.selectItem(at: index)
        }

        switch action {
        case .combo(let combo):
            controls.keyField.stringValue = combo.key
            controls.keyField.textColor = MashDeckDesign.Colors.textPrimary
            for (modifier, button) in controls.modifierButtons {
                button.state = combo.modifiers.contains(modifier) ? .on : .off
            }
            setComboControlsEnabled(true, controls: controls)
            setCommandControlsEnabled(false, controls: controls)
        case .command(let command):
            controls.commandField.stringValue = command
            setCommandPlaceholder(for: .command, field: controls.commandField)
            setComboControlsEnabled(false, controls: controls)
            setCommandControlsEnabled(true, controls: controls)
        case .insertText(let text):
            controls.commandField.stringValue = text
            setCommandPlaceholder(for: .insertText, field: controls.commandField)
            setComboControlsEnabled(false, controls: controls)
            setCommandControlsEnabled(true, controls: controls)
        case .spaceLeft, .spaceRight, .windowCycle, .toggleEnabled, .radialMenu, .hotCommandsMenu, .notificationBrowser, .mouseMove, .primaryClick, .secondaryClick, .toggleProfile, .cyclePointerSensitivity:
            setComboControlsEnabled(false, controls: controls)
            setCommandControlsEnabled(false, controls: controls)
        case .scrollY:
            setComboControlsEnabled(false, controls: controls)
            setCommandControlsEnabled(false, controls: controls)
        case .none:
            setComboControlsEnabled(false, controls: controls)
            setCommandControlsEnabled(false, controls: controls)
        }
    }

    private func applyRadialAction(_ action: MappingAction, to controls: RowControls) {
        let selectedKind = kindForRadial(action: action)
        if let item = controls.actionPopup.itemArray.first(where: { ($0.representedObject as? String) == selectedKind.rawValue }),
           let index = controls.actionPopup.itemArray.firstIndex(of: item) {
            controls.actionPopup.selectItem(at: index)
        }

        switch action {
        case .combo(let combo):
            controls.keyField.stringValue = combo.key
            controls.keyField.textColor = MashDeckDesign.Colors.textPrimary
            for (modifier, button) in controls.modifierButtons {
                button.state = combo.modifiers.contains(modifier) ? .on : .off
            }
            setComboControlsEnabled(true, controls: controls)
            setCommandControlsEnabled(false, controls: controls)
        case .command(let command):
            controls.commandField.stringValue = command
            setCommandPlaceholder(for: .command, field: controls.commandField)
            setComboControlsEnabled(false, controls: controls)
            setCommandControlsEnabled(true, controls: controls)
        case .insertText(let text):
            controls.commandField.stringValue = text
            setCommandPlaceholder(for: .insertText, field: controls.commandField)
            setComboControlsEnabled(false, controls: controls)
            setCommandControlsEnabled(true, controls: controls)
        case .spaceLeft, .spaceRight, .windowCycle, .toggleEnabled:
            setComboControlsEnabled(false, controls: controls)
            setCommandControlsEnabled(false, controls: controls)
        case .radialMenu, .hotCommandsMenu, .notificationBrowser, .mouseMove, .primaryClick, .secondaryClick, .toggleProfile, .cyclePointerSensitivity, .scrollY, .none:
            setComboControlsEnabled(false, controls: controls)
            setCommandControlsEnabled(false, controls: controls)
        }
    }

    private func applyHotAction(_ action: MappingAction, to controls: HotRowControls) {
        let selectedKind = kindForHot(action: action)
        if let item = controls.actionPopup.itemArray.first(where: { ($0.representedObject as? String) == selectedKind.rawValue }),
           let index = controls.actionPopup.itemArray.firstIndex(of: item) {
            controls.actionPopup.selectItem(at: index)
        }

        switch action {
        case .combo(let combo):
            controls.keyField.stringValue = combo.key
            controls.keyField.textColor = MashDeckDesign.Colors.textPrimary
            for (modifier, button) in controls.modifierButtons {
                button.state = combo.modifiers.contains(modifier) ? .on : .off
            }
            setComboControlsEnabled(true, keyField: controls.keyField, modifierButtons: controls.modifierButtons, comboStack: controls.comboStack)
            setCommandControlsEnabled(false, commandField: controls.commandField, commandStack: controls.commandStack)
        case .command(let command):
            controls.commandField.stringValue = command
            setCommandPlaceholder(for: .command, field: controls.commandField)
            setComboControlsEnabled(false, keyField: controls.keyField, modifierButtons: controls.modifierButtons, comboStack: controls.comboStack)
            setCommandControlsEnabled(true, commandField: controls.commandField, commandStack: controls.commandStack)
        case .insertText(let text):
            controls.commandField.stringValue = text
            setCommandPlaceholder(for: .insertText, field: controls.commandField)
            setComboControlsEnabled(false, keyField: controls.keyField, modifierButtons: controls.modifierButtons, comboStack: controls.comboStack)
            setCommandControlsEnabled(true, commandField: controls.commandField, commandStack: controls.commandStack)
        case .spaceLeft, .spaceRight, .windowCycle, .toggleEnabled:
            setComboControlsEnabled(false, keyField: controls.keyField, modifierButtons: controls.modifierButtons, comboStack: controls.comboStack)
            setCommandControlsEnabled(false, commandField: controls.commandField, commandStack: controls.commandStack)
        case .radialMenu, .hotCommandsMenu, .notificationBrowser, .mouseMove, .primaryClick, .secondaryClick, .toggleProfile, .cyclePointerSensitivity, .scrollY, .none:
            setComboControlsEnabled(false, keyField: controls.keyField, modifierButtons: controls.modifierButtons, comboStack: controls.comboStack)
            setCommandControlsEnabled(false, commandField: controls.commandField, commandStack: controls.commandStack)
        }
    }

    private func setComboControlsEnabled(_ enabled: Bool, controls: RowControls) {
        controls.keyField.isEnabled = enabled
        controls.keyField.alphaValue = enabled ? 1.0 : 0.4
        for button in controls.modifierButtons.values {
            button.isEnabled = enabled
            button.alphaValue = enabled ? 1.0 : 0.4
        }
        controls.comboStack.isHidden = !enabled
    }

    private func setCommandControlsEnabled(_ enabled: Bool, controls: RowControls) {
        controls.commandField.isEnabled = enabled
        controls.commandField.alphaValue = enabled ? 1.0 : 0.4
        controls.commandStack.isHidden = !enabled
    }

    private func setCommandPlaceholder(for kind: MappingKind, field: NSTextField) {
        switch kind {
        case .insertText:
            field.placeholderString = "Text to insert"
        default:
            field.placeholderString = "Shell command"
        }
    }

    private func setComboControlsEnabled(_ enabled: Bool, keyField: NSTextField, modifierButtons: [KeyModifier: NSButton], comboStack: NSStackView) {
        keyField.isEnabled = enabled
        keyField.alphaValue = enabled ? 1.0 : 0.4
        for button in modifierButtons.values {
            button.isEnabled = enabled
            button.alphaValue = enabled ? 1.0 : 0.4
        }
        comboStack.isHidden = !enabled
    }

    private func setCommandControlsEnabled(_ enabled: Bool, commandField: NSTextField, commandStack: NSStackView) {
        commandField.isEnabled = enabled
        commandField.alphaValue = enabled ? 1.0 : 0.4
        commandStack.isHidden = !enabled
    }

    @objc private func actionPopupChanged(_ sender: NSPopUpButton) {
        guard let input = actionPopupMap[sender], let controls = rowControls[input] else { return }
        guard let rawKind = sender.selectedItem?.representedObject as? String, let kind = MappingKind(rawValue: rawKind) else { return }
        switch kind {
        case .combo:
            let combo = comboFromControls(controls, fallbackKey: "K")
            applyAction(.combo(combo), to: controls, input: input)
            pendingActions[input] = .combo(combo)
        case .spaceLeft:
            applyAction(.spaceLeft, to: controls, input: input)
            pendingActions[input] = .spaceLeft
        case .spaceRight:
            applyAction(.spaceRight, to: controls, input: input)
            pendingActions[input] = .spaceRight
        case .windowCycle:
            applyAction(.windowCycle, to: controls, input: input)
            pendingActions[input] = .windowCycle
        case .toggleEnabled:
            applyAction(.toggleEnabled, to: controls, input: input)
            pendingActions[input] = .toggleEnabled
        case .radialMenu:
            applyAction(.radialMenu, to: controls, input: input)
            pendingActions[input] = .radialMenu
        case .hotCommandsMenu:
            applyAction(.hotCommandsMenu, to: controls, input: input)
            pendingActions[input] = .hotCommandsMenu
        case .notificationBrowser:
            applyAction(.notificationBrowser, to: controls, input: input)
            pendingActions[input] = .notificationBrowser
        case .command:
            let command = controls.commandField.stringValue
            applyAction(.command(command), to: controls, input: input)
            pendingActions[input] = .command(command)
        case .insertText:
            let text = controls.commandField.stringValue
            applyAction(.insertText(text), to: controls, input: input)
            pendingActions[input] = .insertText(text)
        case .mouseMove:
            applyAction(.mouseMove, to: controls, input: input)
            pendingActions[input] = .mouseMove
        case .primaryClick:
            applyAction(.primaryClick, to: controls, input: input)
            pendingActions[input] = .primaryClick
        case .secondaryClick:
            applyAction(.secondaryClick, to: controls, input: input)
            pendingActions[input] = .secondaryClick
        case .toggleProfile:
            applyAction(.toggleProfile, to: controls, input: input)
            pendingActions[input] = .toggleProfile
        case .cyclePointerSensitivity:
            applyAction(.cyclePointerSensitivity, to: controls, input: input)
            pendingActions[input] = .cyclePointerSensitivity
        case .scrollY:
            applyAction(.scrollY, to: controls, input: input)
            pendingActions[input] = .scrollY
        case .none:
            applyAction(.none, to: controls, input: input)
            pendingActions[input] = MappingAction.none
        }
        updateSaveState()
    }

    @objc private func radialActionPopupChanged(_ sender: NSPopUpButton) {
        guard let controls = radialEditorControls else { return }
        guard let rawKind = sender.selectedItem?.representedObject as? String, let kind = MappingKind(rawValue: rawKind) else { return }
        switch kind {
        case .combo:
            let combo = comboFromControls(controls, fallbackKey: "K")
            applyRadialAction(.combo(combo), to: controls)
            radialPendingActions[selectedRadialDirection] = .combo(combo)
        case .spaceLeft:
            applyRadialAction(.spaceLeft, to: controls)
            radialPendingActions[selectedRadialDirection] = .spaceLeft
        case .spaceRight:
            applyRadialAction(.spaceRight, to: controls)
            radialPendingActions[selectedRadialDirection] = .spaceRight
        case .windowCycle:
            applyRadialAction(.windowCycle, to: controls)
            radialPendingActions[selectedRadialDirection] = .windowCycle
        case .toggleEnabled:
            applyRadialAction(.toggleEnabled, to: controls)
            radialPendingActions[selectedRadialDirection] = .toggleEnabled
        case .command:
            let command = controls.commandField.stringValue
            applyRadialAction(.command(command), to: controls)
            radialPendingActions[selectedRadialDirection] = .command(command)
        case .insertText:
            let text = controls.commandField.stringValue
            applyRadialAction(.insertText(text), to: controls)
            radialPendingActions[selectedRadialDirection] = .insertText(text)
        case .radialMenu, .hotCommandsMenu, .notificationBrowser, .mouseMove, .primaryClick, .secondaryClick, .toggleProfile, .cyclePointerSensitivity, .scrollY:
            applyRadialAction(.none, to: controls)
            radialPendingActions[selectedRadialDirection] = MappingAction.none
        case .none:
            applyRadialAction(.none, to: controls)
            radialPendingActions[selectedRadialDirection] = MappingAction.none
        }
        updateSaveState()
        refreshRadialPreview()
    }

    @objc private func hotActionPopupChanged(_ sender: NSPopUpButton) {
        guard let index = hotActionPopupMap[sender], hotPendingItems.indices.contains(index) else { return }
        let controls = hotRowControls[index]
        guard let rawKind = sender.selectedItem?.representedObject as? String, let kind = MappingKind(rawValue: rawKind) else { return }
        switch kind {
        case .combo:
            let combo = comboFromControls(keyField: controls.keyField, modifierButtons: controls.modifierButtons, fallbackKey: "K")
            applyHotAction(.combo(combo), to: controls)
            hotPendingItems[index].action = .combo(combo)
        case .spaceLeft:
            applyHotAction(.spaceLeft, to: controls)
            hotPendingItems[index].action = .spaceLeft
        case .spaceRight:
            applyHotAction(.spaceRight, to: controls)
            hotPendingItems[index].action = .spaceRight
        case .windowCycle:
            applyHotAction(.windowCycle, to: controls)
            hotPendingItems[index].action = .windowCycle
        case .toggleEnabled:
            applyHotAction(.toggleEnabled, to: controls)
            hotPendingItems[index].action = .toggleEnabled
        case .command:
            let command = controls.commandField.stringValue
            applyHotAction(.command(command), to: controls)
            hotPendingItems[index].action = .command(command)
        case .insertText:
            let text = controls.commandField.stringValue
            applyHotAction(.insertText(text), to: controls)
            hotPendingItems[index].action = .insertText(text)
        case .radialMenu, .hotCommandsMenu, .notificationBrowser, .mouseMove, .primaryClick, .secondaryClick, .toggleProfile, .cyclePointerSensitivity, .scrollY:
            applyHotAction(.none, to: controls)
            hotPendingItems[index].action = .none
        case .none:
            applyHotAction(.none, to: controls)
            hotPendingItems[index].action = .none
        }
        updateSaveState()
    }

    @objc private func modifierChanged(_ sender: NSButton) {
        guard let mapping = modifierButtonMap[sender] else { return }
        updateComboFromControls(for: mapping.input)
    }

    @objc private func radialModifierChanged(_ sender: NSButton) {
        updateComboFromControls(for: selectedRadialDirection)
    }

    @objc private func hotModifierChanged(_ sender: NSButton) {
        guard let mapping = hotModifierButtonMap[sender] else { return }
        updateHotComboFromControls(index: mapping.index)
    }

    @objc private func radialColorChanged(_ sender: NSColorWell) {
        radialPendingColors[selectedRadialDirection] = sender.color
        updateSaveState()
        refreshRadialPreview()
    }

    @objc private func selectRadialImage() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if #available(macOS 12.0, *) {
            panel.allowedContentTypes = [.png, .jpeg, .tiff, .gif, .heic]
        } else {
            panel.allowedFileTypes = ["png", "jpg", "jpeg", "tiff", "gif", "heic"]
        }
        panel.beginSheetModal(for: view.window ?? NSApp.mainWindow ?? NSWindow()) { [weak self] response in
            guard response == .OK, let url = panel.url, let self else { return }
            self.storeRadialImage(from: url)
        }
    }

    @objc private func clearRadialImage() {
        radialPendingImagePaths[selectedRadialDirection] = ""
        radialImageView?.image = nil
        updateSaveState()
        refreshRadialPreview()
    }

    func controlTextDidChange(_ obj: Notification) {
        guard let field = obj.object as? NSTextField else { return }
        if let input = keyFieldMap[field] {
            updateComboFromControls(for: input)
            return
        }
        if let input = commandFieldMap[field] {
            updateCommandFromControls(for: input)
            return
        }
        if let index = hotLabelFieldMap[field] {
            updateHotLabelFromControls(index: index)
            return
        }
        if let index = hotKeyFieldMap[field] {
            updateHotComboFromControls(index: index)
            return
        }
        if let index = hotCommandFieldMap[field] {
            updateHotCommandFromControls(index: index)
            return
        }
        if field === radialEditorControls?.keyField {
            updateComboFromControls(for: selectedRadialDirection)
            return
        }
        if field === radialEditorControls?.commandField {
            updateCommandFromControls(for: selectedRadialDirection)
            return
        }
        if field === radialLabelField {
            radialPendingLabels[selectedRadialDirection] = field.stringValue
            updateSaveState()
            refreshRadialPreview()
            return
        }
        if field === radialIconField {
            radialPendingIcons[selectedRadialDirection] = field.stringValue
            updateSaveState()
            refreshRadialPreview()
        }
    }

    private func updateComboFromControls(for input: ControlInput) {
        guard let controls = rowControls[input] else { return }
        guard let rawKind = controls.actionPopup.selectedItem?.representedObject as? String, MappingKind(rawValue: rawKind) == .combo else { return }
        let normalizedKey = KeyCombo.normalizeKey(controls.keyField.stringValue)
        guard KeyCombo.isValidKeyToken(normalizedKey) else {
            controls.keyField.textColor = MashDeckDesign.Colors.error
            return
        }
        controls.keyField.textColor = MashDeckDesign.Colors.textPrimary
        let combo = comboFromControls(controls, fallbackKey: nil)
        pendingActions[input] = .combo(combo)
        updateSaveState()
    }

    private func updateCommandFromControls(for input: ControlInput) {
        guard let controls = rowControls[input] else { return }
        guard let rawKind = controls.actionPopup.selectedItem?.representedObject as? String,
              let kind = MappingKind(rawValue: rawKind),
              kind == .command || kind == .insertText else { return }
        let text = controls.commandField.stringValue
        pendingActions[input] = kind == .insertText ? .insertText(text) : .command(text)
        updateSaveState()
    }

    private func updateComboFromControls(for direction: RadialDirection) {
        guard let controls = radialEditorControls else { return }
        guard let rawKind = controls.actionPopup.selectedItem?.representedObject as? String, MappingKind(rawValue: rawKind) == .combo else { return }
        let normalizedKey = KeyCombo.normalizeKey(controls.keyField.stringValue)
        guard KeyCombo.isValidKeyToken(normalizedKey) else {
            controls.keyField.textColor = MashDeckDesign.Colors.error
            return
        }
        controls.keyField.textColor = MashDeckDesign.Colors.textPrimary
        let combo = comboFromControls(controls, fallbackKey: nil)
        radialPendingActions[direction] = .combo(combo)
        updateSaveState()
        refreshRadialPreview()
    }

    private func updateCommandFromControls(for direction: RadialDirection) {
        guard let controls = radialEditorControls else { return }
        guard let rawKind = controls.actionPopup.selectedItem?.representedObject as? String,
              let kind = MappingKind(rawValue: rawKind),
              kind == .command || kind == .insertText else { return }
        let text = controls.commandField.stringValue
        radialPendingActions[direction] = kind == .insertText ? .insertText(text) : .command(text)
        updateSaveState()
        refreshRadialPreview()
    }

    private func storeRadialImage(from url: URL) {
        guard let image = NSImage(contentsOf: url) else { return }
        let normalized = normalizedImage(image, size: 32)
        guard let data = pngData(from: normalized) else { return }
        do {
            let directory = try radialImagesDirectory()
            let filename = "radial-\(selectedRadialDirection.rawValue).png"
            let fileURL = directory.appendingPathComponent(filename)
            try data.write(to: fileURL, options: [.atomic])
            radialPendingImagePaths[selectedRadialDirection] = fileURL.path
            radialImageView?.image = NSImage(contentsOf: fileURL)
            updateSaveState()
            refreshRadialPreview()
        } catch {
            presentError(error)
        }
    }

    private func radialImagesDirectory() throws -> URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = support.appendingPathComponent("MashDeck").appendingPathComponent("RadialIcons")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func normalizedImage(_ image: NSImage, size: CGFloat) -> NSImage {
        let targetSize = NSSize(width: size, height: size)
        let result = NSImage(size: targetSize)
        result.lockFocus()
        NSColor.clear.set()
        NSRect(origin: .zero, size: targetSize).fill()
        let imageSize = image.size
        let scale = max(targetSize.width / imageSize.width, targetSize.height / imageSize.height)
        let scaledSize = NSSize(width: imageSize.width * scale, height: imageSize.height * scale)
        let origin = NSPoint(
            x: (targetSize.width - scaledSize.width) / 2,
            y: (targetSize.height - scaledSize.height) / 2
        )
        image.draw(in: NSRect(origin: origin, size: scaledSize))
        result.unlockFocus()
        return result
    }

    private func pngData(from image: NSImage) -> Data? {
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else {
            return nil
        }
        return rep.representation(using: .png, properties: [:])
    }

    private func comboFromControls(_ controls: RowControls, fallbackKey: String?) -> KeyCombo {
        comboFromControls(keyField: controls.keyField, modifierButtons: controls.modifierButtons, fallbackKey: fallbackKey)
    }

    private func comboFromControls(keyField: NSTextField, modifierButtons: [KeyModifier: NSButton], fallbackKey: String?) -> KeyCombo {
        var keyToken = keyField.stringValue
        let normalized = KeyCombo.normalizeKey(keyToken)
        if !KeyCombo.isValidKeyToken(normalized) {
            if let fallbackKey {
                keyToken = fallbackKey
                keyField.stringValue = fallbackKey
                keyField.textColor = MashDeckDesign.Colors.textPrimary
            } else {
                keyField.textColor = MashDeckDesign.Colors.error
            }
        } else {
            keyField.textColor = MashDeckDesign.Colors.textPrimary
        }

        let resolvedKey = KeyCombo.normalizeKey(keyField.stringValue)
        let modifiers = modifierButtons.compactMap { modifier, button -> KeyModifier? in
            button.state == .on ? modifier : nil
        }
        return KeyCombo(key: resolvedKey, modifiers: modifiers)
    }

    @objc private func resetDefaults() {
        pendingActions = ControlInput.allCases.reduce(into: [:]) { result, input in
            result[input] = store.defaultAction(for: input)
        }
        radialPendingActions = RadialDirection.allCases.reduce(into: [:]) { result, direction in
            result[direction] = radialStore.defaultAction(for: direction)
        }
        radialPendingLabels = RadialDirection.allCases.reduce(into: [:]) { result, direction in
            result[direction] = radialStore.defaultLabel(for: direction)
        }
        radialPendingIcons = RadialDirection.allCases.reduce(into: [:]) { result, direction in
            result[direction] = radialStore.defaultIcon(for: direction)
        }
        radialPendingColors = RadialDirection.allCases.reduce(into: [:]) { result, direction in
            result[direction] = radialStore.defaultColor(for: direction) ?? NSColor.systemTeal
        }
        radialPendingImagePaths = RadialDirection.allCases.reduce(into: [:]) { result, direction in
            result[direction] = radialStore.defaultImagePath(for: direction) ?? ""
        }
        hotPendingItems = hotStore.defaultItems()
        for input in ControlInput.allCases {
            guard let controls = rowControls[input] else { continue }
            applyAction(pendingActions[input] ?? .none, to: controls, input: input)
        }
        selectRadialDirection(selectedRadialDirection)
        rebuildHotCommandsList()
        updateSaveState()
        refreshRadialPreview()
    }

    @objc private func saveMappings() {
        store.setActions(pendingActions)
        radialStore.setActions(radialPendingActions)
        radialStore.setLabels(radialPendingLabels)
        radialStore.setIcons(radialPendingIcons)
        radialStore.setColors(radialPendingColors)
        radialStore.setImagePaths(radialPendingImagePaths)
        hotStore.setItems(hotPendingItems)
        updateSaveState()
    }

    @objc private func exportMappings() {
        let panel = NSSavePanel()
        if #available(macOS 12.0, *) {
            panel.allowedContentTypes = [.json]
        } else {
            panel.allowedFileTypes = ["json"]
        }
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "mashdeck-mappings.json"
        panel.beginSheetModal(for: view.window ?? NSApp.mainWindow ?? NSWindow()) { [weak self] response in
            guard response == .OK, let url = panel.url, let self else { return }
            do {
                let payload = self.exportPayload()
                let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
                try data.write(to: url, options: [.atomic])
            } catch {
                self.presentError(error)
            }
        }
    }

    @objc private func importMappings() {
        let panel = NSOpenPanel()
        if #available(macOS 12.0, *) {
            panel.allowedContentTypes = [.json]
        } else {
            panel.allowedFileTypes = ["json"]
        }
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.beginSheetModal(for: view.window ?? NSApp.mainWindow ?? NSWindow()) { [weak self] response in
            guard response == .OK, let url = panel.url, let self else { return }
            do {
                let data = try Data(contentsOf: url)
                let object = try JSONSerialization.jsonObject(with: data, options: [])
                let loaded = self.loadMappingsPayload(from: object)
                self.pendingActions = ControlInput.allCases.reduce(into: [:]) { result, input in
                    if let action = loaded.actions[input] {
                        result[input] = action
                    } else {
                        result[input] = self.store.action(for: input)
                    }
                }
                self.radialPendingActions = RadialDirection.allCases.reduce(into: [:]) { result, direction in
                    if let action = loaded.radialActions[direction] {
                        result[direction] = action
                    } else {
                        result[direction] = self.radialStore.action(for: direction)
                    }
                }
                self.radialPendingLabels = RadialDirection.allCases.reduce(into: [:]) { result, direction in
                    if let label = loaded.radialLabels[direction] {
                        result[direction] = label
                    } else {
                        result[direction] = self.radialStore.label(for: direction)
                    }
                }
                self.radialPendingIcons = RadialDirection.allCases.reduce(into: [:]) { result, direction in
                    if let icon = loaded.radialIcons[direction] {
                        result[direction] = icon
                    } else {
                        result[direction] = self.radialStore.icon(for: direction)
                    }
                }
                self.radialPendingColors = RadialDirection.allCases.reduce(into: [:]) { result, direction in
                    if let color = loaded.radialColors[direction] {
                        result[direction] = color
                    } else {
                        result[direction] = self.radialStore.color(for: direction) ?? NSColor.systemTeal
                    }
                }
                self.radialPendingImagePaths = RadialDirection.allCases.reduce(into: [:]) { result, direction in
                    if let path = loaded.radialImages[direction] {
                        result[direction] = path
                    } else {
                        result[direction] = self.radialStore.imagePath(for: direction) ?? ""
                    }
                }
                if !loaded.hotCommands.isEmpty {
                    self.hotPendingItems = loaded.hotCommands
                } else {
                    self.hotPendingItems = self.hotStore.items()
                }
                for input in ControlInput.allCases {
                    guard let controls = self.rowControls[input] else { continue }
                    self.applyAction(self.pendingActions[input] ?? .none, to: controls, input: input)
                }
                self.selectRadialDirection(self.selectedRadialDirection)
                self.refreshRadialPreview()
                self.rebuildHotCommandsList()
                self.updateSaveState()
            } catch {
                self.presentError(error)
            }
        }
    }

    private func updateSaveState() {
        guard let saveButton else { return }
        let isDirtyInputs = ControlInput.allCases.contains { input in
            pendingActions[input] != store.action(for: input)
        }
        let isDirtyRadial = RadialDirection.allCases.contains { direction in
            radialPendingActions[direction] != radialStore.action(for: direction)
        }
        let isDirtyLabels = RadialDirection.allCases.contains { direction in
            radialPendingLabels[direction] != radialStore.label(for: direction)
        }
        let isDirtyIcons = RadialDirection.allCases.contains { direction in
            radialPendingIcons[direction] != radialStore.icon(for: direction)
        }
        let isDirtyColors = RadialDirection.allCases.contains { direction in
            let pending = (radialPendingColors[direction] ?? NSColor.systemTeal).hexString
            let stored = (radialStore.color(for: direction) ?? NSColor.systemTeal).hexString
            return pending != stored
        }
        let isDirtyImages = RadialDirection.allCases.contains { direction in
            radialPendingImagePaths[direction] != (radialStore.imagePath(for: direction) ?? "")
        }
        let isDirtyHot = hotPendingItems != hotStore.items()
        saveButton.isEnabled = isDirtyInputs || isDirtyRadial || isDirtyLabels || isDirtyIcons || isDirtyColors || isDirtyImages || isDirtyHot
    }

    private func selectRadialDirection(_ direction: RadialDirection) {
        selectedRadialDirection = direction
        radialPreview?.selectedDirection = direction
        loadRadialControls(for: direction)
    }

    private func loadRadialControls(for direction: RadialDirection) {
        guard let controls = radialEditorControls else { return }
        let action = radialPendingActions[direction] ?? radialStore.action(for: direction)
        applyRadialAction(action, to: controls)
        radialLabelField?.stringValue = radialPendingLabels[direction] ?? radialStore.label(for: direction)
        radialIconField?.stringValue = radialPendingIcons[direction] ?? radialStore.icon(for: direction)
        let color = radialPendingColors[direction] ?? radialStore.color(for: direction) ?? NSColor.systemTeal
        radialColorWell?.color = color
        let imagePath = radialPendingImagePaths[direction] ?? radialStore.imagePath(for: direction) ?? ""
        radialImageView?.image = imagePath.isEmpty ? nil : NSImage(contentsOfFile: imagePath)
    }

    private func refreshRadialPreview() {
        let slots = RadialDirection.allCases.map { direction in
            RadialMenuSlot(
                direction: direction,
                action: radialPendingActions[direction] ?? radialStore.action(for: direction),
                label: radialPendingLabels[direction] ?? radialStore.label(for: direction),
                icon: radialPendingIcons[direction] ?? radialStore.icon(for: direction),
                color: radialPendingColors[direction] ?? radialStore.color(for: direction),
                imagePath: radialPendingImagePaths[direction] ?? radialStore.imagePath(for: direction)
            )
        }
        radialPreview?.slots = slots
    }

    private func exportPayload() -> [String: Any] {
        let mappingPayload = ControlInput.allCases.reduce(into: [String: String]()) { result, input in
            result[input.rawValue] = pendingActions[input]?.storageValue ?? store.action(for: input).storageValue
        }
        let radialActions = RadialDirection.allCases.reduce(into: [String: String]()) { result, direction in
            result[String(direction.rawValue)] = radialPendingActions[direction]?.storageValue ?? radialStore.action(for: direction).storageValue
        }
        let radialLabels = RadialDirection.allCases.reduce(into: [String: String]()) { result, direction in
            result[String(direction.rawValue)] = radialPendingLabels[direction] ?? radialStore.label(for: direction)
        }
        let radialIcons = RadialDirection.allCases.reduce(into: [String: String]()) { result, direction in
            result[String(direction.rawValue)] = radialPendingIcons[direction] ?? radialStore.icon(for: direction)
        }
        let radialColors = RadialDirection.allCases.reduce(into: [String: String]()) { result, direction in
            let color = radialPendingColors[direction] ?? radialStore.color(for: direction) ?? NSColor.systemTeal
            result[String(direction.rawValue)] = color.hexString
        }
        let radialImages = RadialDirection.allCases.reduce(into: [String: String]()) { result, direction in
            result[String(direction.rawValue)] = radialPendingImagePaths[direction] ?? radialStore.imagePath(for: direction) ?? ""
        }
        let hotCommands = hotPendingItems.map { item in
            [
                "label": item.label,
                "action": item.action.storageValue
            ]
        }
        return [
            "mappings": mappingPayload,
            "radial": [
                "actions": radialActions,
                "labels": radialLabels,
                "icons": radialIcons,
                "colors": radialColors,
                "images": radialImages
            ],
            "hotCommands": hotCommands
        ]
    }

    private func loadMappingsPayload(from object: Any) -> (actions: [ControlInput: MappingAction], radialActions: [RadialDirection: MappingAction], radialLabels: [RadialDirection: String], radialIcons: [RadialDirection: String], radialColors: [RadialDirection: NSColor], radialImages: [RadialDirection: String], hotCommands: [HotCommandItem]) {
        if let legacy = object as? [String: String] {
            return (actions: actionsFromMap(legacy), radialActions: [:], radialLabels: [:], radialIcons: [:], radialColors: [:], radialImages: [:], hotCommands: [])
        }
        guard let dict = object as? [String: Any] else {
            return (actions: [:], radialActions: [:], radialLabels: [:], radialIcons: [:], radialColors: [:], radialImages: [:], hotCommands: [])
        }
        let actions = actionsFromMap(dict["mappings"] as? [String: String] ?? [:])
        let radialDict = dict["radial"] as? [String: Any] ?? [:]
        let radialActions = radialActionsFromMap(radialDict["actions"] as? [String: String] ?? [:])
        let radialLabels = radialLabelsFromMap(radialDict["labels"] as? [String: String] ?? [:])
        let radialIcons = radialIconsFromMap(radialDict["icons"] as? [String: String] ?? [:])
        let radialColors = radialColorsFromMap(radialDict["colors"] as? [String: String] ?? [:])
        let radialImages = radialImagesFromMap(radialDict["images"] as? [String: String] ?? [:])
        let hotCommands = hotCommandsFromPayload(dict["hotCommands"])
        return (actions: actions, radialActions: radialActions, radialLabels: radialLabels, radialIcons: radialIcons, radialColors: radialColors, radialImages: radialImages, hotCommands: hotCommands)
    }

    private func actionsFromMap(_ map: [String: String]) -> [ControlInput: MappingAction] {
        var result: [ControlInput: MappingAction] = [:]
        for (key, value) in map {
            guard let input = ControlInput(rawValue: key), let action = MappingAction.fromStorage(value) else { continue }
            result[input] = action
        }
        return result
    }

    private func radialActionsFromMap(_ map: [String: String]) -> [RadialDirection: MappingAction] {
        var result: [RadialDirection: MappingAction] = [:]
        for (key, value) in map {
            guard let raw = Int(key), let direction = RadialDirection(rawValue: raw), let action = MappingAction.fromStorage(value) else { continue }
            result[direction] = action
        }
        return result
    }

    private func radialLabelsFromMap(_ map: [String: String]) -> [RadialDirection: String] {
        var result: [RadialDirection: String] = [:]
        for (key, value) in map {
            guard let raw = Int(key), let direction = RadialDirection(rawValue: raw) else { continue }
            result[direction] = value
        }
        return result
    }

    private func radialIconsFromMap(_ map: [String: String]) -> [RadialDirection: String] {
        var result: [RadialDirection: String] = [:]
        for (key, value) in map {
            guard let raw = Int(key), let direction = RadialDirection(rawValue: raw) else { continue }
            result[direction] = value
        }
        return result
    }

    private func radialColorsFromMap(_ map: [String: String]) -> [RadialDirection: NSColor] {
        var result: [RadialDirection: NSColor] = [:]
        for (key, value) in map {
            guard let raw = Int(key), let direction = RadialDirection(rawValue: raw), let color = NSColor(hex: value) else { continue }
            result[direction] = color
        }
        return result
    }

    private func radialImagesFromMap(_ map: [String: String]) -> [RadialDirection: String] {
        var result: [RadialDirection: String] = [:]
        for (key, value) in map {
            guard let raw = Int(key), let direction = RadialDirection(rawValue: raw) else { continue }
            result[direction] = value
        }
        return result
    }

    private func hotCommandsFromPayload(_ payload: Any?) -> [HotCommandItem] {
        guard let items = payload as? [[String: Any]] else { return [] }
        var result: [HotCommandItem] = []
        for item in items {
            let label = item["label"] as? String ?? ""
            let actionValue = item["action"] as? String ?? ""
            guard let action = MappingAction.fromStorage(actionValue) else { continue }
            result.append(HotCommandItem(label: label, action: action))
        }
        return result
    }
}
