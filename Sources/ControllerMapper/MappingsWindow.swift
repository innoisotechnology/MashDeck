import AppKit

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
}

private enum MappingKind: String {
    case combo
    case spaceLeft
    case spaceRight
    case windowCycle
    case toggleEnabled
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
        case .scrollY:
            return "Scroll (variable speed)"
        case .none:
            return "None"
        }
    }
}

final class MappingsViewController: NSViewController, NSTextFieldDelegate {
    private let store: MappingStore
    private var rowControls: [ControlInput: RowControls] = [:]
    private var actionPopupMap: [NSPopUpButton: ControlInput] = [:]
    private var keyFieldMap: [NSTextField: ControlInput] = [:]
    private var modifierButtonMap: [NSButton: (input: ControlInput, modifier: KeyModifier)] = [:]
    private var pendingActions: [ControlInput: MappingAction] = [:]
    private var saveButton: NSButton?

    private struct RowControls {
        let actionPopup: NSPopUpButton
        let keyField: NSTextField
        let modifierButtons: [KeyModifier: NSButton]
        let comboStack: NSStackView
    }

    init(store: MappingStore) {
        self.store = store
        super.init(nibName: nil, bundle: nil)
        self.pendingActions = ControlInput.allCases.reduce(into: [:]) { result, input in
            result[input] = store.action(for: input)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let container = NSView()
        container.translatesAutoresizingMaskIntoConstraints = false

        let header = NSTextField(labelWithString: "Assign actions to controller inputs.")
        header.font = NSFont.systemFont(ofSize: 16, weight: .semibold)
        header.translatesAutoresizingMaskIntoConstraints = false

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false

        for input in ControlInput.allCases {
            let row = makeRow(for: input)
            stack.addArrangedSubview(row)
        }

        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        let documentView = NSView()
        documentView.translatesAutoresizingMaskIntoConstraints = false
        documentView.addSubview(stack)
        scrollView.documentView = documentView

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

        container.addSubview(header)
        container.addSubview(scrollView)
        container.addSubview(footerStack)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: container.topAnchor, constant: 18),
            header.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 18),
            header.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -18),

            scrollView.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 12),
            scrollView.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 18),
            scrollView.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -18),
            scrollView.bottomAnchor.constraint(equalTo: footerStack.topAnchor, constant: -12),

            footerStack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 18),
            footerStack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -18),
            footerStack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -18)
        ])

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: documentView.topAnchor),
            stack.leadingAnchor.constraint(equalTo: documentView.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: documentView.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: documentView.bottomAnchor),
            stack.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor)
        ])

        self.view = container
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

        let controlsStack = NSStackView(views: [actionPopup, comboStack])
        controlsStack.orientation = .vertical
        controlsStack.spacing = 8
        controlsStack.alignment = .leading

        let row = NSStackView(views: [label, controlsStack])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 12

        let controls = RowControls(actionPopup: actionPopup, keyField: keyField, modifierButtons: modifierButtons, comboStack: comboStack)
        rowControls[input] = controls

        applyAction(pendingActions[input] ?? store.action(for: input), to: controls, input: input)
        return row
    }

    private func allowedKinds(for input: ControlInput) -> [MappingKind] {
        if input == .rightStickY {
            return [.scrollY, .none]
        }
        return [.combo, .spaceLeft, .spaceRight, .windowCycle, .toggleEnabled, .none]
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
        case .scrollY:
            return .scrollY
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
        case .spaceLeft, .spaceRight, .windowCycle, .toggleEnabled:
            setComboControlsEnabled(false, controls: controls)
        case .scrollY:
            setComboControlsEnabled(false, controls: controls)
        case .none:
            setComboControlsEnabled(false, controls: controls)
        }
    }

    private func setComboControlsEnabled(_ enabled: Bool, controls: RowControls) {
        controls.keyField.isEnabled = enabled
        controls.keyField.alphaValue = enabled ? 1.0 : 0.4
        for button in controls.modifierButtons.values {
            button.isEnabled = enabled
            button.alphaValue = enabled ? 1.0 : 0.4
        }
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
        case .scrollY:
            applyAction(.scrollY, to: controls, input: input)
            pendingActions[input] = .scrollY
        case .none:
            applyAction(.none, to: controls, input: input)
            pendingActions[input] = MappingAction.none
        }
        updateSaveState()
    }

    @objc private func modifierChanged(_ sender: NSButton) {
        guard let mapping = modifierButtonMap[sender] else { return }
        updateComboFromControls(for: mapping.input)
    }

    func controlTextDidChange(_ obj: Notification) {
        guard let field = obj.object as? NSTextField, let input = keyFieldMap[field] else { return }
        updateComboFromControls(for: input)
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
        for input in ControlInput.allCases {
            guard let controls = rowControls[input] else { continue }
            applyAction(pendingActions[input] ?? .none, to: controls, input: input)
        }
        updateSaveState()
    }

    @objc private func saveMappings() {
        store.setActions(pendingActions)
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
                try self.store.exportMappings(to: url)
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
                let loaded = try self.store.loadMappings(from: url)
                self.pendingActions = ControlInput.allCases.reduce(into: [:]) { result, input in
                    if let action = loaded[input] {
                        result[input] = action
                    } else {
                        result[input] = self.store.action(for: input)
                    }
                }
                for input in ControlInput.allCases {
                    guard let controls = self.rowControls[input] else { continue }
                    self.applyAction(self.pendingActions[input] ?? .none, to: controls, input: input)
                }
                self.updateSaveState()
            } catch {
                self.presentError(error)
            }
        }
    }

    private func updateSaveState() {
        guard let saveButton else { return }
        let isDirty = ControlInput.allCases.contains { input in
            pendingActions[input] != store.action(for: input)
        }
        saveButton.isEnabled = isDirty
    }
}
