import AppKit
import QuartzCore

struct HotCommandItem: Equatable {
    var label: String
    var action: MappingAction

    var displayLabel: String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return trimmed
        }
        return action.label
    }
}

final class HotCommandStore {
    private let defaults: UserDefaults
    private let key = "mashdeck.hotCommands"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func items() -> [HotCommandItem] {
        guard let data = defaults.data(forKey: key) else {
            return defaultItems()
        }
        do {
            let payload = try JSONDecoder().decode([PayloadItem].self, from: data)
            return payload.compactMap { item in
                guard let action = MappingAction.fromStorage(item.action) else { return nil }
                return HotCommandItem(label: item.label, action: action)
            }
        } catch {
            return defaultItems()
        }
    }

    func setItems(_ items: [HotCommandItem]) {
        let payload = items.map { PayloadItem(label: $0.label, action: $0.action.storageValue) }
        if let data = try? JSONEncoder().encode(payload) {
            defaults.set(data, forKey: key)
        }
    }

    func resetToDefaults() {
        defaults.removeObject(forKey: key)
    }

    func defaultItems() -> [HotCommandItem] {
        []
    }

    private struct PayloadItem: Codable {
        let label: String
        let action: String
    }
}

final class HotCommandController {
    private let store: HotCommandStore
    private let window: HotCommandPanel
    private let listView: HotCommandListView
    private let listHeightConstraint: NSLayoutConstraint
    private let deadzone: CGFloat = 0.35
    private let maxVisibleRows = 8
    private let axisCooldown: CFTimeInterval = 0.18
    private let focusRestoreDelay: TimeInterval = 0.12
    private var defaultsObserver: Any?
    private var lastAxisStep: CFTimeInterval = 0
    private var lastAxisDirection: Int = 0
    private var items: [HotCommandItem] = []
    private var selectedIndex: Int = 0
    private var startIndex: Int = 0
    private var previousApp: NSRunningApplication?

    var onActionSelected: ((HotCommandItem, Int) -> Void)?

    init(store: HotCommandStore) {
        self.store = store
        self.listView = HotCommandListView(maxVisibleRows: maxVisibleRows)

        let contentView = GlassPanel(frame: .zero)
        contentView.translatesAutoresizingMaskIntoConstraints = false
        contentView.cornerRadius = MashDeckDesign.Radius.xl

        let titleLabel = NSTextField(labelWithString: "Hot Commands")
        titleLabel.font = MashDeckDesign.Typography.headline(size: 16)
        titleLabel.textColor = MashDeckDesign.Colors.textPrimary

        let hintLabel = NSTextField(labelWithString: "A: Run   B: Close")
        hintLabel.font = MashDeckDesign.Typography.caption(size: 11)
        hintLabel.textColor = MashDeckDesign.Colors.textMuted

        listView.translatesAutoresizingMaskIntoConstraints = false
        listHeightConstraint = listView.heightAnchor.constraint(equalToConstant: listView.height(for: 1))

        let headerStack = NSStackView(views: [titleLabel, hintLabel])
        headerStack.orientation = .horizontal
        headerStack.distribution = .equalSpacing
        headerStack.alignment = .centerY

        let stack = NSStackView(views: [headerStack, listView])
        stack.orientation = .vertical
        stack.spacing = MashDeckDesign.Spacing.md
        stack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(stack)

        NSLayoutConstraint.activate([
            listHeightConstraint,
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: MashDeckDesign.Spacing.lg),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: MashDeckDesign.Spacing.lg),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -MashDeckDesign.Spacing.lg),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -MashDeckDesign.Spacing.lg)
        ])

        let panel = HotCommandPanel(contentRect: NSRect(x: 0, y: 0, width: 420, height: 360), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .fullScreenAuxiliary]
        panel.ignoresMouseEvents = true
        panel.contentView = contentView
        self.window = panel

        defaultsObserver = DistributedNotificationCenter.default().addObserver(
            forName: ConfigCLI.notificationName,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.refreshItems()
            if self.isVisible {
                self.updateList()
            }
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
            self.refreshItems()
            self.selectedIndex = 0
            self.startIndex = 0
            self.lastAxisDirection = 0
            self.lastAxisStep = 0
            self.previousApp = NSWorkspace.shared.frontmostApplication
            self.updateList()
            self.centerWindow()
            self.window.orderFrontRegardless()
            self.listView.animateIn()
        }
    }

    func hide() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.listView.animateOut { [weak self] in
                self?.window.orderOut(nil)
            }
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

    func confirmSelection() {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.confirmSelection()
            }
            return
        }
        guard !items.isEmpty else {
            closeImmediately()
            restorePreviousFocus()
            return
        }
        let item = items[selectedIndex]
        let index = selectedIndex
        closeImmediately()
        restorePreviousFocus()
        DispatchQueue.main.asyncAfter(deadline: .now() + focusRestoreDelay) { [weak self] in
            self?.onActionSelected?(item, index)
        }
    }

    func restorePreviousFocus() {
        guard let previousApp else { return }
        if previousApp.bundleIdentifier == Bundle.main.bundleIdentifier {
            return
        }
        _ = previousApp.activate(options: [.activateIgnoringOtherApps])
    }

    func moveSelection(delta: Int) {
        guard !items.isEmpty else { return }
        let count = items.count
        let next = (selectedIndex + delta + count) % count
        selectedIndex = next
        updateList()
    }

    func updateAxis(y: CGFloat) {
        let direction: Int
        if y > deadzone {
            direction = -1
        } else if y < -deadzone {
            direction = 1
        } else {
            lastAxisDirection = 0
            return
        }

        let now = CACurrentMediaTime()
        if direction != lastAxisDirection || now - lastAxisStep > axisCooldown {
            moveSelection(delta: direction)
            lastAxisStep = now
            lastAxisDirection = direction
        }
    }

    private func refreshItems() {
        items = store.items()
    }

    private func updateList() {
        guard !items.isEmpty else {
            listView.update(items: [], selectedIndex: nil, startIndex: 0)
            updateLayout()
            return
        }

        if selectedIndex < startIndex {
            startIndex = selectedIndex
        } else if selectedIndex >= startIndex + maxVisibleRows {
            startIndex = selectedIndex - maxVisibleRows + 1
        }
        listView.update(items: items, selectedIndex: selectedIndex, startIndex: startIndex)
        updateLayout()
    }

    private func updateLayout() {
        let visibleCount = max(1, min(items.count, maxVisibleRows))
        listHeightConstraint.constant = listView.height(for: visibleCount)
        window.contentView?.layoutSubtreeIfNeeded()
        if let contentView = window.contentView {
            window.setContentSize(contentView.fittingSize)
        }
    }

    private func centerWindow() {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        let size = window.frame.size
        let origin = NSPoint(x: screenFrame.midX - size.width / 2, y: screenFrame.midY - size.height / 2)
        window.setFrameOrigin(origin)
    }

    private func closeImmediately() {
        window.orderOut(nil)
    }
}

final class HotCommandPanel: NSPanel {
    override var canBecomeKey: Bool {
        false
    }

    override var canBecomeMain: Bool {
        false
    }
}

final class HotCommandListView: NSView {
    private let stack: NSStackView
    private let emptyLabel: NSTextField
    private var rows: [HotCommandRowView] = []
    private let maxVisibleRows: Int
    private let rowSpacing: CGFloat = MashDeckDesign.Spacing.sm

    init(maxVisibleRows: Int) {
        self.maxVisibleRows = maxVisibleRows
        self.stack = NSStackView()
        self.emptyLabel = NSTextField(labelWithString: "No hot commands yet")
        super.init(frame: .zero)

        wantsLayer = true
        layer?.cornerRadius = MashDeckDesign.Radius.md
        layer?.cornerCurve = .continuous
        layer?.backgroundColor = NSColor.black.withAlphaComponent(0.12).cgColor

        emptyLabel.font = MashDeckDesign.Typography.body(size: 13)
        emptyLabel.textColor = MashDeckDesign.Colors.textMuted
        emptyLabel.alignment = .center

        stack.orientation = .vertical
        stack.spacing = rowSpacing
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false

        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: MashDeckDesign.Spacing.sm),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MashDeckDesign.Spacing.sm),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -MashDeckDesign.Spacing.sm),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -MashDeckDesign.Spacing.sm)
        ])

        for _ in 0..<maxVisibleRows {
            let row = HotCommandRowView()
            row.translatesAutoresizingMaskIntoConstraints = false
            row.heightAnchor.constraint(equalToConstant: HotCommandRowView.rowHeight).isActive = true
            rows.append(row)
            stack.addArrangedSubview(row)
        }

        update(items: [], selectedIndex: nil, startIndex: 0)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(items: [HotCommandItem], selectedIndex: Int?, startIndex: Int) {
        if items.isEmpty {
            rows.forEach { $0.isHidden = true }
            if emptyLabel.superview == nil {
                stack.addArrangedSubview(emptyLabel)
            }
            return
        }

        emptyLabel.removeFromSuperview()
        for (rowIndex, row) in rows.enumerated() {
            let itemIndex = startIndex + rowIndex
            if itemIndex < items.count {
                let item = items[itemIndex]
                let isSelected = itemIndex == selectedIndex
                row.apply(item: item, selected: isSelected, showDetail: !item.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                row.isHidden = false
            } else {
                row.isHidden = true
            }
        }
    }

    func height(for visibleCount: Int) -> CGFloat {
        let rowsHeight = CGFloat(visibleCount) * HotCommandRowView.rowHeight
        let gaps = CGFloat(max(0, visibleCount - 1)) * rowSpacing
        let padding = MashDeckDesign.Spacing.sm * 2
        return rowsHeight + gaps + padding
    }

    func animateIn() {
        alphaValue = 0.0
        NSAnimationContext.runAnimationGroup { context in
            context.duration = MashDeckDesign.Animation.fast
            animator().alphaValue = 1.0
        }
    }

    func animateOut(completion: @escaping () -> Void) {
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = MashDeckDesign.Animation.fast
            self.animator().alphaValue = 0.0
        }, completionHandler: {
            self.alphaValue = 1.0
            completion()
        })
    }
}

final class HotCommandRowView: NSView {
    static let rowHeight: CGFloat = 44

    private let titleField = NSTextField(labelWithString: "")
    private let detailField = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = MashDeckDesign.Radius.md
        layer?.cornerCurve = .continuous
        layer?.backgroundColor = NSColor.clear.cgColor

        titleField.font = MashDeckDesign.Typography.title(size: 13)
        titleField.textColor = MashDeckDesign.Colors.textPrimary
        titleField.lineBreakMode = .byTruncatingTail

        detailField.font = MashDeckDesign.Typography.caption(size: 11)
        detailField.textColor = MashDeckDesign.Colors.textMuted
        detailField.lineBreakMode = .byTruncatingTail

        let stack = NSStackView(views: [titleField, detailField])
        stack.orientation = .vertical
        stack.spacing = 2
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false

        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MashDeckDesign.Spacing.md),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -MashDeckDesign.Spacing.md),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func apply(item: HotCommandItem, selected: Bool, showDetail: Bool) {
        titleField.stringValue = item.displayLabel
        detailField.stringValue = showDetail ? item.action.label : ""
        detailField.isHidden = !showDetail
        updateSelection(selected)
    }

    private func updateSelection(_ selected: Bool) {
        if selected {
            layer?.backgroundColor = MashDeckDesign.Colors.accent.withAlphaComponent(0.25).cgColor
            titleField.textColor = MashDeckDesign.Colors.textPrimary
            detailField.textColor = MashDeckDesign.Colors.textSecondary
        } else {
            layer?.backgroundColor = NSColor.clear.cgColor
            titleField.textColor = MashDeckDesign.Colors.textPrimary
            detailField.textColor = MashDeckDesign.Colors.textMuted
        }
    }
}
