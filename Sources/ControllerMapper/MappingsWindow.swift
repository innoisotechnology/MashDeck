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

final class MappingsViewController: NSViewController {
    private let store: MappingStore
    private var popups: [ControlInput: NSPopUpButton] = [:]

    init(store: MappingStore) {
        self.store = store
        super.init(nibName: nil, bundle: nil)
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

        let footerStack = NSStackView(views: [resetButton])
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

        let popup = NSPopUpButton()
        popup.translatesAutoresizingMaskIntoConstraints = false
        popup.font = NSFont.systemFont(ofSize: 13)
        popup.controlSize = .regular
        let actions = availableActions(for: input)
        actions.forEach { action in
            popup.addItem(withTitle: action.label)
            popup.lastItem?.representedObject = action.rawValue
        }
        let selected = store.action(for: input)
        if let index = actions.firstIndex(of: selected) {
            popup.selectItem(at: index)
        }
        popup.target = self
        popup.action = #selector(popupChanged(_:))
        popups[input] = popup

        let row = NSStackView(views: [label, popup])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 12
        return row
    }

    private func availableActions(for input: ControlInput) -> [ControlAction] {
        switch input {
        case .rightStickY:
            return ControlAction.stickActions
        default:
            return ControlAction.buttonActions
        }
    }

    @objc private func popupChanged(_ sender: NSPopUpButton) {
        guard let input = popups.first(where: { $0.value === sender })?.key else { return }
        guard let value = sender.selectedItem?.representedObject as? String,
              let action = ControlAction(rawValue: value) else { return }
        store.setAction(action, for: input)
    }

    @objc private func resetDefaults() {
        store.resetToDefaults()
        for (input, popup) in popups {
            let actions = availableActions(for: input)
            let selected = store.action(for: input)
            if let index = actions.firstIndex(of: selected) {
                popup.selectItem(at: index)
            }
        }
    }
}
