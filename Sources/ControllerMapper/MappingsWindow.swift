import AppKit
import UniformTypeIdentifiers

final class MappingsWindowController: NSWindowController {
    private static let defaultSize = NSSize(width: 900, height: 760)
    private static let minimumSize = NSSize(width: 800, height: 640)

    init(store: MappingStore) {
        let viewController = MappingsViewController(store: store)
        let window = NSWindow(contentViewController: viewController)
        window.title = "MashDeck Mappings"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.setContentSize(Self.defaultSize)
        window.minSize = Self.minimumSize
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
    private let stack: NSStackView
    private let scrollView: NSScrollView

    init(title: String, stack: NSStackView) {
        self.stack = stack
        self.scrollView = NSScrollView()
        super.init(nibName: nil, bundle: nil)
        self.title = title
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        scrollView.hasVerticalScroller = true
        scrollView.documentView = stack
        stack.translatesAutoresizingMaskIntoConstraints = true
        view = scrollView
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        let contentSize = scrollView.contentSize
        let fittingHeight = stack.fittingSize.height
        let height = max(contentSize.height, fittingHeight)
        let width = max(contentSize.width, scrollView.bounds.width)
        stack.frame = NSRect(x: 0, y: 0, width: width, height: height)
    }
}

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
        let bounds = self.bounds
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let outerRadius = min(bounds.width, bounds.height) * 0.45
        let innerRadius = outerRadius * 0.2

        NSColor(calibratedWhite: 0.08, alpha: 0.08).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 16, yRadius: 16).fill()

        for slot in slots {
            let centerAngle = slot.direction.angleRadians
            let startAngle = (centerAngle - (.pi / 8)) * 180 / .pi
            let endAngle = (centerAngle + (.pi / 8)) * 180 / .pi
            let path = NSBezierPath()
            path.move(to: center)
            path.appendArc(withCenter: center, radius: outerRadius, startAngle: startAngle, endAngle: endAngle, clockwise: false)
            path.close()

            let isSelected = slot.direction == selectedDirection
            let baseColor = slot.color ?? NSColor.systemTeal
            let fillColor = isSelected ? baseColor.withAlphaComponent(0.85) : baseColor.withAlphaComponent(0.6)
            fillColor.setFill()
            path.fill()

            NSColor(calibratedWhite: 0.18, alpha: 0.9).setStroke()
            path.lineWidth = 1
            path.stroke()

            let labelRadius = outerRadius * 0.68
            let labelPoint = CGPoint(
                x: center.x + cos(centerAngle) * labelRadius,
                y: center.y + sin(centerAngle) * labelRadius
            )
            drawSlotLabel(slot, at: labelPoint, isSelected: isSelected)
        }

        NSColor(calibratedWhite: 0.12, alpha: 0.9).setFill()
        NSBezierPath(ovalIn: CGRect(x: center.x - innerRadius, y: center.y - innerRadius, width: innerRadius * 2, height: innerRadius * 2)).fill()
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let dx = point.x - center.x
        let dy = point.y - center.y
        let radius = hypot(dx, dy)
        let outerRadius = min(bounds.width, bounds.height) * 0.45
        if radius < outerRadius * 0.2 || radius > outerRadius * 1.05 { return }
        if let direction = RadialDirection.from(x: dx, y: dy) {
            onSelect?(direction)
        }
    }

    private func drawSlotLabel(_ slot: RadialMenuSlot, at point: CGPoint, isSelected: Bool) {
        let textColor = isSelected ? NSColor.white : NSColor(calibratedWhite: 0.92, alpha: 0.95)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center

        if let imagePath = slot.imagePath, !imagePath.isEmpty, let image = NSImage(contentsOfFile: imagePath) {
            let imageRect = CGRect(x: point.x - 12, y: point.y - 4, width: 24, height: 24)
            image.draw(in: imageRect)
        }

        let icon = slot.icon.trimmingCharacters(in: .whitespacesAndNewlines)
        if !icon.isEmpty {
            let iconAttributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 16, weight: .regular),
                .foregroundColor: textColor,
                .paragraphStyle: paragraph
            ]
            let iconRect = CGRect(x: point.x - 20, y: point.y - 6, width: 40, height: 18)
            icon.draw(in: iconRect, withAttributes: iconAttributes)
        }

        let labelAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 10, weight: .semibold),
            .foregroundColor: textColor,
            .paragraphStyle: paragraph
        ]
        let label = slot.displayLabel
        let labelRect = CGRect(x: point.x - 36, y: point.y - 20, width: 72, height: 20)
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
    case command
    case scrollY
    case none

    var title: String {
        switch self {
        case .combo:
            return "Combo"
        case .spaceLeft:
            return "Space Left (system)"
        case .spaceRight:
            return "Space Right (system)"
        case .windowCycle:
            return "Window Cycle (system)"
        case .toggleEnabled:
            return "Toggle Enable/Disable"
        case .radialMenu:
            return "Radial Menu"
        case .command:
            return "Command (terminal)"
        case .scrollY:
            return "Scroll (variable speed)"
        case .none:
            return "None"
        }
    }
}

final class MappingsViewController: NSViewController, NSTextFieldDelegate {
    private let store: MappingStore
    private let radialStore: RadialMenuStore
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
    private var saveButton: NSButton?
    private weak var tabViewController: NSTabViewController?
    private weak var radialStack: NSStackView?
    private var radialEditorControls: RowControls?
    private var radialLabelField: NSTextField?
    private var radialIconField: NSTextField?
    private var radialColorWell: NSColorWell?
    private var radialImageView: NSImageView?
    private var radialPreview: RadialConfigPreview?
    private var selectedRadialDirection: RadialDirection = .north

    private struct RowControls {
        let actionPopup: NSPopUpButton
        let keyField: NSTextField
        let modifierButtons: [KeyModifier: NSButton]
        let comboStack: NSStackView
        let commandField: NSTextField
        let commandStack: NSStackView
    }

    init(store: MappingStore) {
        self.store = store
        self.radialStore = RadialMenuStore()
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
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let container = NSView()
        container.translatesAutoresizingMaskIntoConstraints = false

        let tabViewController = NSTabViewController()
        self.tabViewController = tabViewController

        let controllerStack = NSStackView()
        controllerStack.orientation = .vertical
        controllerStack.spacing = 14
        controllerStack.translatesAutoresizingMaskIntoConstraints = false

        let controllerHeader = NSTextField(labelWithString: "Assign actions to controller inputs.")
        controllerHeader.font = NSFont.systemFont(ofSize: 16, weight: .semibold)
        controllerHeader.translatesAutoresizingMaskIntoConstraints = false
        controllerStack.addArrangedSubview(controllerHeader)

        for input in ControlInput.allCases {
            let row = makeRow(for: input)
            controllerStack.addArrangedSubview(row)
        }

        let controllerViewController = MappingsTabViewController(title: "Controller", stack: controllerStack)
        tabViewController.addChild(controllerViewController)

        let radialStack = NSStackView()
        radialStack.orientation = .vertical
        radialStack.spacing = 14
        radialStack.translatesAutoresizingMaskIntoConstraints = false
        self.radialStack = radialStack

        let radialHeader = NSTextField(labelWithString: "Radial Menu (Eight Directions)")
        radialHeader.font = NSFont.systemFont(ofSize: 16, weight: .semibold)
        radialHeader.translatesAutoresizingMaskIntoConstraints = false
        radialStack.addArrangedSubview(radialHeader)

        buildRadialConfig(into: radialStack)

        let radialViewController = MappingsTabViewController(title: "Radial Menu", stack: radialStack)
        tabViewController.addChild(radialViewController)

        let resetButton = NSButton(title: "Reset to Defaults", target: self, action: #selector(resetDefaults))
        resetButton.bezelStyle = .rounded
        resetButton.font = NSFont.systemFont(ofSize: 13, weight: .medium)

        let exportButton = NSButton(title: "Export…", target: self, action: #selector(exportMappings))
        exportButton.bezelStyle = .rounded
        exportButton.font = NSFont.systemFont(ofSize: 13, weight: .medium)

        let importButton = NSButton(title: "Import…", target: self, action: #selector(importMappings))
        importButton.bezelStyle = .rounded
        importButton.font = NSFont.systemFont(ofSize: 13, weight: .medium)

        let saveButton = NSButton(title: "Save", target: self, action: #selector(saveMappings))
        saveButton.bezelStyle = .rounded
        saveButton.font = NSFont.systemFont(ofSize: 13, weight: .medium)
        saveButton.isEnabled = false
        self.saveButton = saveButton

        let footerStack = NSStackView(views: [resetButton, importButton, exportButton, saveButton])
        footerStack.orientation = .horizontal
        footerStack.alignment = .centerY
        footerStack.distribution = .gravityAreas
        footerStack.translatesAutoresizingMaskIntoConstraints = false

        addChild(tabViewController)
        let tabView = tabViewController.view
        tabView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(tabView)
        container.addSubview(footerStack)

        NSLayoutConstraint.activate([
            tabView.topAnchor.constraint(equalTo: container.topAnchor, constant: 16),
            tabView.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            tabView.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            tabView.bottomAnchor.constraint(equalTo: footerStack.topAnchor, constant: -12),

            footerStack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 18),
            footerStack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -18),
            footerStack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -18)
        ])

        self.view = container
    }

    func selectTab(identifier: String) {
        guard let tabViewController else { return }
        if let index = tabViewController.tabViewItems.firstIndex(where: { $0.label.lowercased() == identifier.lowercased() || ($0.identifier as? String) == identifier }) {
            tabViewController.selectedTabViewItemIndex = index
        }
    }

    

    private func makeRow(for input: ControlInput) -> NSView {
        let label = NSTextField(labelWithString: input.label)
        label.font = NSFont.systemFont(ofSize: 14, weight: .medium)
        label.alignment = .left
        label.setContentHuggingPriority(.defaultHigh, for: .horizontal)

        let actionPopup = NSPopUpButton()
        actionPopup.translatesAutoresizingMaskIntoConstraints = false
        actionPopup.font = NSFont.systemFont(ofSize: 13)
        actionPopup.controlSize = .regular
        let kinds = allowedKinds(for: input)
        kinds.forEach { kind in
            actionPopup.addItem(withTitle: kind.title)
            actionPopup.lastItem?.representedObject = kind.rawValue
        }
        actionPopup.target = self
        actionPopup.action = #selector(actionPopupChanged(_:))
        actionPopupMap[actionPopup] = input

        let keyField = NSTextField()
        keyField.placeholderString = "Key (A, 1, F1, Tab, Arrow Up)"
        keyField.font = NSFont.systemFont(ofSize: 13)
        keyField.isEditable = true
        keyField.isBordered = true
        keyField.translatesAutoresizingMaskIntoConstraints = false
        keyField.widthAnchor.constraint(greaterThanOrEqualToConstant: 160).isActive = true
        keyField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        keyField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        keyField.delegate = self
        keyFieldMap[keyField] = input

        var modifierButtons: [KeyModifier: NSButton] = [:]
        let modifierStack = NSStackView()
        modifierStack.orientation = .horizontal
        modifierStack.spacing = 8
        modifierStack.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        modifierStack.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        for modifier in KeyModifier.displayOrder {
            let button = NSButton(checkboxWithTitle: modifier.displayName, target: self, action: #selector(modifierChanged(_:)))
            button.font = NSFont.systemFont(ofSize: 12)
            modifierButtons[modifier] = button
            modifierButtonMap[button] = (input: input, modifier: modifier)
            modifierStack.addArrangedSubview(button)
        }

        let comboStack = NSStackView(views: [modifierStack, keyField])
        comboStack.orientation = .horizontal
        comboStack.spacing = 10
        comboStack.alignment = .centerY

        let commandField = NSTextField()
        commandField.placeholderString = "Command (runs in /bin/zsh -lc)"
        commandField.font = NSFont.systemFont(ofSize: 13)
        commandField.isEditable = true
        commandField.isBordered = true
        commandField.translatesAutoresizingMaskIntoConstraints = false
        commandField.widthAnchor.constraint(greaterThanOrEqualToConstant: 320).isActive = true
        commandField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        commandField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        commandField.delegate = self
        commandFieldMap[commandField] = input

        let commandStack = NSStackView(views: [commandField])
        commandStack.orientation = .horizontal
        commandStack.alignment = .centerY

        let controlsStack = NSStackView(views: [actionPopup, comboStack, commandStack])
        controlsStack.orientation = .vertical
        controlsStack.spacing = 8
        controlsStack.alignment = .leading

        let row = NSStackView(views: [label, controlsStack])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 12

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
        return row
    }

    private func buildRadialConfig(into stack: NSStackView) {
        let preview = RadialConfigPreview(frame: NSRect(x: 0, y: 0, width: 360, height: 360))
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
            preview.heightAnchor.constraint(equalToConstant: 360)
        ])

        let editorStack = makeRadialEditorStack()

        let contentStack = NSStackView(views: [previewContainer, editorStack])
        contentStack.orientation = .horizontal
        contentStack.spacing = 20
        contentStack.alignment = .top
        contentStack.distribution = .fillProportionally

        stack.addArrangedSubview(contentStack)

        selectRadialDirection(selectedRadialDirection)
        refreshRadialPreview()
    }

    private func makeRadialEditorStack() -> NSStackView {
        let actionPopup = NSPopUpButton()
        actionPopup.translatesAutoresizingMaskIntoConstraints = false
        actionPopup.font = NSFont.systemFont(ofSize: 13)
        actionPopup.controlSize = .regular
        let kinds = allowedKindsForRadial()
        kinds.forEach { kind in
            actionPopup.addItem(withTitle: kind.title)
            actionPopup.lastItem?.representedObject = kind.rawValue
        }
        actionPopup.target = self
        actionPopup.action = #selector(radialActionPopupChanged(_:))

        let keyField = NSTextField()
        keyField.placeholderString = "Key (A, 1, F1, Tab, Arrow Up)"
        keyField.font = NSFont.systemFont(ofSize: 13)
        keyField.isEditable = true
        keyField.isBordered = true
        keyField.translatesAutoresizingMaskIntoConstraints = false
        keyField.widthAnchor.constraint(greaterThanOrEqualToConstant: 160).isActive = true
        keyField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        keyField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        keyField.delegate = self

        var modifierButtons: [KeyModifier: NSButton] = [:]
        let modifierStack = NSStackView()
        modifierStack.orientation = .horizontal
        modifierStack.spacing = 8
        modifierStack.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        modifierStack.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        for modifier in KeyModifier.displayOrder {
            let button = NSButton(checkboxWithTitle: modifier.displayName, target: self, action: #selector(radialModifierChanged(_:)))
            button.font = NSFont.systemFont(ofSize: 12)
            modifierButtons[modifier] = button
            modifierStack.addArrangedSubview(button)
        }

        let comboStack = NSStackView(views: [modifierStack, keyField])
        comboStack.orientation = .horizontal
        comboStack.spacing = 10
        comboStack.alignment = .centerY

        let commandField = NSTextField()
        commandField.placeholderString = "Command (runs in /bin/zsh -lc)"
        commandField.font = NSFont.systemFont(ofSize: 13)
        commandField.isEditable = true
        commandField.isBordered = true
        commandField.translatesAutoresizingMaskIntoConstraints = false
        commandField.widthAnchor.constraint(greaterThanOrEqualToConstant: 320).isActive = true
        commandField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        commandField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        commandField.delegate = self

        let commandStack = NSStackView(views: [commandField])
        commandStack.orientation = .horizontal
        commandStack.alignment = .centerY

        let labelField = NSTextField()
        labelField.placeholderString = "Label (optional)"
        labelField.font = NSFont.systemFont(ofSize: 13)
        labelField.isEditable = true
        labelField.isBordered = true
        labelField.translatesAutoresizingMaskIntoConstraints = false
        labelField.widthAnchor.constraint(greaterThanOrEqualToConstant: 160).isActive = true
        labelField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        labelField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        labelField.delegate = self
        self.radialLabelField = labelField

        let iconField = NSTextField()
        iconField.placeholderString = "Icon"
        iconField.font = NSFont.systemFont(ofSize: 13)
        iconField.isEditable = true
        iconField.isBordered = true
        iconField.translatesAutoresizingMaskIntoConstraints = false
        iconField.widthAnchor.constraint(equalToConstant: 70).isActive = true
        iconField.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        iconField.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        iconField.delegate = self
        self.radialIconField = iconField

        let colorWell = NSColorWell()
        colorWell.controlSize = .regular
        colorWell.target = self
        colorWell.action = #selector(radialColorChanged(_:))
        self.radialColorWell = colorWell

        let imageView = NSImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.wantsLayer = true
        imageView.layer?.cornerRadius = 4
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.widthAnchor.constraint(equalToConstant: 28).isActive = true
        imageView.heightAnchor.constraint(equalToConstant: 28).isActive = true
        self.radialImageView = imageView

        let imageButton = NSButton(title: "Image…", target: self, action: #selector(selectRadialImage))
        imageButton.bezelStyle = .rounded
        imageButton.font = NSFont.systemFont(ofSize: 12)

        let clearButton = NSButton(title: "Clear", target: self, action: #selector(clearRadialImage))
        clearButton.bezelStyle = .rounded
        clearButton.font = NSFont.systemFont(ofSize: 12)

        let metaStack = NSStackView(views: [iconField, labelField, colorWell, imageView, imageButton, clearButton])
        metaStack.orientation = .horizontal
        metaStack.spacing = 8
        metaStack.alignment = .centerY

        let controlsStack = NSStackView(views: [actionPopup, comboStack, commandStack, metaStack])
        controlsStack.orientation = .vertical
        controlsStack.spacing = 10
        controlsStack.alignment = .leading

        let helper = NSTextField(labelWithString: "Click a wedge to edit its action, label, and icon.")
        helper.font = NSFont.systemFont(ofSize: 12)
        helper.textColor = .secondaryLabelColor

        let editorStack = NSStackView(views: [controlsStack, helper])
        editorStack.orientation = .vertical
        editorStack.spacing = 12
        editorStack.alignment = .leading

        radialEditorControls = RowControls(
            actionPopup: actionPopup,
            keyField: keyField,
            modifierButtons: modifierButtons,
            comboStack: comboStack,
            commandField: commandField,
            commandStack: commandStack
        )
        return editorStack
    }

    private func allowedKinds(for input: ControlInput) -> [MappingKind] {
        if input == .rightStickY {
            return [.scrollY, .none]
        }
        return [.combo, .command, .spaceLeft, .spaceRight, .windowCycle, .toggleEnabled, .radialMenu, .none]
    }

    private func allowedKindsForRadial() -> [MappingKind] {
        [.combo, .command, .spaceLeft, .spaceRight, .windowCycle, .toggleEnabled, .none]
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
        case .command:
            return allowedKinds(for: input).contains(.command) ? .command : .none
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
        case .radialMenu, .scrollY:
            return .none
        case .command:
            return .command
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
            controls.keyField.textColor = .labelColor
            for (modifier, button) in controls.modifierButtons {
                button.state = combo.modifiers.contains(modifier) ? .on : .off
            }
            setComboControlsEnabled(true, controls: controls)
            setCommandControlsEnabled(false, controls: controls)
        case .command(let command):
            controls.commandField.stringValue = command
            setComboControlsEnabled(false, controls: controls)
            setCommandControlsEnabled(true, controls: controls)
        case .spaceLeft, .spaceRight, .windowCycle, .toggleEnabled, .radialMenu:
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
            controls.keyField.textColor = .labelColor
            for (modifier, button) in controls.modifierButtons {
                button.state = combo.modifiers.contains(modifier) ? .on : .off
            }
            setComboControlsEnabled(true, controls: controls)
            setCommandControlsEnabled(false, controls: controls)
        case .command(let command):
            controls.commandField.stringValue = command
            setComboControlsEnabled(false, controls: controls)
            setCommandControlsEnabled(true, controls: controls)
        case .spaceLeft, .spaceRight, .windowCycle, .toggleEnabled:
            setComboControlsEnabled(false, controls: controls)
            setCommandControlsEnabled(false, controls: controls)
        case .radialMenu, .scrollY, .none:
            setComboControlsEnabled(false, controls: controls)
            setCommandControlsEnabled(false, controls: controls)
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
        case .command:
            let command = controls.commandField.stringValue
            applyAction(.command(command), to: controls, input: input)
            pendingActions[input] = .command(command)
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
        case .radialMenu, .scrollY:
            applyRadialAction(.none, to: controls)
            radialPendingActions[selectedRadialDirection] = MappingAction.none
        case .none:
            applyRadialAction(.none, to: controls)
            radialPendingActions[selectedRadialDirection] = MappingAction.none
        }
        updateSaveState()
        refreshRadialPreview()
    }

    @objc private func modifierChanged(_ sender: NSButton) {
        guard let mapping = modifierButtonMap[sender] else { return }
        updateComboFromControls(for: mapping.input)
    }

    @objc private func radialModifierChanged(_ sender: NSButton) {
        updateComboFromControls(for: selectedRadialDirection)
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
            controls.keyField.textColor = .systemRed
            return
        }
        controls.keyField.textColor = .labelColor
        let combo = comboFromControls(controls, fallbackKey: nil)
        pendingActions[input] = .combo(combo)
        updateSaveState()
    }

    private func updateCommandFromControls(for input: ControlInput) {
        guard let controls = rowControls[input] else { return }
        guard let rawKind = controls.actionPopup.selectedItem?.representedObject as? String, MappingKind(rawValue: rawKind) == .command else { return }
        let command = controls.commandField.stringValue
        pendingActions[input] = .command(command)
        updateSaveState()
    }

    private func updateComboFromControls(for direction: RadialDirection) {
        guard let controls = radialEditorControls else { return }
        guard let rawKind = controls.actionPopup.selectedItem?.representedObject as? String, MappingKind(rawValue: rawKind) == .combo else { return }
        let normalizedKey = KeyCombo.normalizeKey(controls.keyField.stringValue)
        guard KeyCombo.isValidKeyToken(normalizedKey) else {
            controls.keyField.textColor = .systemRed
            return
        }
        controls.keyField.textColor = .labelColor
        let combo = comboFromControls(controls, fallbackKey: nil)
        radialPendingActions[direction] = .combo(combo)
        updateSaveState()
        refreshRadialPreview()
    }

    private func updateCommandFromControls(for direction: RadialDirection) {
        guard let controls = radialEditorControls else { return }
        guard let rawKind = controls.actionPopup.selectedItem?.representedObject as? String, MappingKind(rawValue: rawKind) == .command else { return }
        let command = controls.commandField.stringValue
        radialPendingActions[direction] = .command(command)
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
        var keyToken = controls.keyField.stringValue
        let normalized = KeyCombo.normalizeKey(keyToken)
        if !KeyCombo.isValidKeyToken(normalized) {
            if let fallbackKey {
                keyToken = fallbackKey
                controls.keyField.stringValue = fallbackKey
                controls.keyField.textColor = .labelColor
            } else {
                controls.keyField.textColor = .systemRed
            }
        } else {
            controls.keyField.textColor = .labelColor
        }

        let resolvedKey = KeyCombo.normalizeKey(controls.keyField.stringValue)
        let modifiers = controls.modifierButtons.compactMap { modifier, button -> KeyModifier? in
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
        for input in ControlInput.allCases {
            guard let controls = rowControls[input] else { continue }
            applyAction(pendingActions[input] ?? .none, to: controls, input: input)
        }
        selectRadialDirection(selectedRadialDirection)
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
                for input in ControlInput.allCases {
                    guard let controls = self.rowControls[input] else { continue }
                    self.applyAction(self.pendingActions[input] ?? .none, to: controls, input: input)
                }
                self.selectRadialDirection(self.selectedRadialDirection)
                self.refreshRadialPreview()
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
        saveButton.isEnabled = isDirtyInputs || isDirtyRadial || isDirtyLabels || isDirtyIcons || isDirtyColors || isDirtyImages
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
        return [
            "mappings": mappingPayload,
            "radial": [
                "actions": radialActions,
                "labels": radialLabels,
                "icons": radialIcons,
                "colors": radialColors,
                "images": radialImages
            ]
        ]
    }

    private func loadMappingsPayload(from object: Any) -> (actions: [ControlInput: MappingAction], radialActions: [RadialDirection: MappingAction], radialLabels: [RadialDirection: String], radialIcons: [RadialDirection: String], radialColors: [RadialDirection: NSColor], radialImages: [RadialDirection: String]) {
        if let legacy = object as? [String: String] {
            return (actions: actionsFromMap(legacy), radialActions: [:], radialLabels: [:], radialIcons: [:], radialColors: [:], radialImages: [:])
        }
        guard let dict = object as? [String: Any] else {
            return (actions: [:], radialActions: [:], radialLabels: [:], radialIcons: [:], radialColors: [:], radialImages: [:])
        }
        let actions = actionsFromMap(dict["mappings"] as? [String: String] ?? [:])
        let radialDict = dict["radial"] as? [String: Any] ?? [:]
        let radialActions = radialActionsFromMap(radialDict["actions"] as? [String: String] ?? [:])
        let radialLabels = radialLabelsFromMap(radialDict["labels"] as? [String: String] ?? [:])
        let radialIcons = radialIconsFromMap(radialDict["icons"] as? [String: String] ?? [:])
        let radialColors = radialColorsFromMap(radialDict["colors"] as? [String: String] ?? [:])
        let radialImages = radialImagesFromMap(radialDict["images"] as? [String: String] ?? [:])
        return (actions: actions, radialActions: radialActions, radialLabels: radialLabels, radialIcons: radialIcons, radialColors: radialColors, radialImages: radialImages)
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
}
