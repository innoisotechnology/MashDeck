import AppKit
import Foundation

struct NotificationItem: Equatable {
    let title: String
    let body: String
    let timestamp: TimeInterval
    let windowIndex: Int?
    let tabIndex: Int?
    let viewIndex: Int?
    let sessionName: String?
    let sessionGuid: String?
    let id: String

    var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return trimmed
        }
        return "Notification"
    }

    var detailLine: String {
        let trimmedBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedBody.isEmpty {
            return trimmedBody
        }
        if let sessionName, !sessionName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return sessionName
        }
        return ""
    }

    var locationLine: String {
        guard let windowIndex, let tabIndex, let viewIndex else { return "" }
        let session = sessionName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let sessionLabel = session.isEmpty ? "Session" : session
        return "\(sessionLabel) (w\(windowIndex) t\(tabIndex) v\(viewIndex))"
    }

    var guidSuffix: String {
        guard let sessionGuid, !sessionGuid.isEmpty else { return "" }
        let suffix = String(sessionGuid.suffix(6))
        return "GUID \(suffix)"
    }
}

final class NotificationStore {
    private let logPath: String
    private let maxItems: Int
    private let defaults: UserDefaults
    private let readKey = "mashdeck.notifications.readIds"
    private let filterKey = "mashdeck.notifications.filter"
    private let dedupeKey = "mashdeck.notifications.deduplicate"

    init(logPath: String = "/tmp/iterm2-notify.log", maxItems: Int = 200, defaults: UserDefaults = .standard) {
        self.logPath = logPath
        self.maxItems = maxItems
        self.defaults = defaults
    }

    func items() -> [NotificationItem] {
        guard let data = FileManager.default.contents(atPath: logPath),
              let text = String(data: data, encoding: .utf8) else {
            return []
        }
        var parsed: [NotificationItem] = []
        for line in text.split(separator: "\n") {
            guard let item = NotificationStore.parseLine(String(line)) else { continue }
            parsed.append(item)
        }
        let filter = currentFilter()
        if filter != "All" {
            parsed = parsed.filter { $0.title == filter }
        }
        if isDeduplicating() {
            parsed = deduplicated(parsed)
        }
        if parsed.count > maxItems {
            parsed = Array(parsed.suffix(maxItems))
        }
        return parsed.sorted { $0.timestamp > $1.timestamp }
    }

    func currentFilter() -> String {
        defaults.string(forKey: filterKey) ?? "Alert"
    }

    func setFilter(_ filter: String) {
        defaults.set(filter, forKey: filterKey)
    }

    func isDeduplicating() -> Bool {
        if defaults.object(forKey: dedupeKey) == nil {
            return true
        }
        return defaults.bool(forKey: dedupeKey)
    }

    func setDeduplicating(_ enabled: Bool) {
        defaults.set(enabled, forKey: dedupeKey)
    }

    func isRead(_ item: NotificationItem) -> Bool {
        readIds().contains(item.id)
    }

    func markRead(_ item: NotificationItem) {
        var ids = readIds()
        ids.insert(item.id)
        defaults.set(Array(ids), forKey: readKey)
    }

    private static func parseLine(_ line: String) -> NotificationItem? {
        guard let data = line.data(using: .utf8) else { return nil }
        do {
            if let obj = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] {
                let title = obj["title"] as? String ?? ""
                let body = obj["body"] as? String ?? ""
                let timestamp = obj["timestamp"] as? TimeInterval ?? 0
                let windowIndex = obj["windowIndex"] as? Int
                let tabIndex = obj["tabIndex"] as? Int
                let viewIndex = obj["viewIndex"] as? Int
                let sessionName = obj["sessionName"] as? String
                let sessionGuid = obj["sessionGuid"] as? String
                let idSeed = "\(timestamp)|\(sessionGuid ?? "")|\(title)|\(body)"
                let id = String(idSeed.hashValue)
                return NotificationItem(title: title, body: body, timestamp: timestamp, windowIndex: windowIndex, tabIndex: tabIndex, viewIndex: viewIndex, sessionName: sessionName, sessionGuid: sessionGuid, id: id)
            }
        } catch {
            return nil
        }
        return nil
    }

    private func readIds() -> Set<String> {
        let stored = defaults.array(forKey: readKey) as? [String] ?? []
        return Set(stored)
    }

    private func deduplicated(_ items: [NotificationItem]) -> [NotificationItem] {
        var latestByKey: [String: NotificationItem] = [:]
        for item in items {
            let key: String
            if let guid = item.sessionGuid, !guid.isEmpty {
                key = guid
            } else {
                key = "\(item.title)|\(item.sessionName ?? "")"
            }
            if let existing = latestByKey[key] {
                if item.timestamp >= existing.timestamp {
                    latestByKey[key] = item
                }
            } else {
                latestByKey[key] = item
            }
        }
        return Array(latestByKey.values)
    }
}

final class NotificationBrowserController {
    private let store: NotificationStore
    private let window: NotificationPanel
    private let listView: NotificationListView
    private let filterPopup: NSPopUpButton
    private let dedupeToggle: NSButton
    private let listHeightConstraint: NSLayoutConstraint
    private let deadzone: CGFloat = 0.35
    private let maxVisibleRows = 6
    private let axisCooldown: CFTimeInterval = 0.18
    private var refreshTimer: Timer?
    private var lastAxisStep: CFTimeInterval = 0
    private var lastAxisDirection: Int = 0
    private var items: [NotificationItem] = []
    private var selectedIndex: Int = 0
    private var startIndex: Int = 0
    private var previousApp: NSRunningApplication?

    init(store: NotificationStore) {
        self.store = store
        self.listView = NotificationListView(maxVisibleRows: maxVisibleRows)

        let contentView = GlassPanel(frame: .zero)
        contentView.translatesAutoresizingMaskIntoConstraints = false
        contentView.cornerRadius = MashDeckDesign.Radius.xl

        let titleLabel = NSTextField(labelWithString: "Notifications")
        titleLabel.font = MashDeckDesign.Typography.headline(size: 16)
        titleLabel.textColor = MashDeckDesign.Colors.textPrimary

        let hintLabel = NSTextField(labelWithString: "A: Open   B: Close")
        hintLabel.font = MashDeckDesign.Typography.caption(size: 11)
        hintLabel.textColor = MashDeckDesign.Colors.textMuted

        let popup = NSPopUpButton()
        popup.translatesAutoresizingMaskIntoConstraints = false
        popup.font = MashDeckDesign.Typography.caption(size: 11)
        popup.addItem(withTitle: "Alert")
        popup.addItem(withTitle: "All")
        let currentFilter = store.currentFilter()
        if let index = popup.itemTitles.firstIndex(of: currentFilter) {
            popup.selectItem(at: index)
        }
        self.filterPopup = popup
        let dedupe = NSButton(checkboxWithTitle: "Group", target: nil, action: nil)
        dedupe.font = MashDeckDesign.Typography.caption(size: 11)
        dedupe.state = store.isDeduplicating() ? .on : .off
        self.dedupeToggle = dedupe

        listView.translatesAutoresizingMaskIntoConstraints = false
        listHeightConstraint = listView.heightAnchor.constraint(equalToConstant: listView.height(for: 1))

        let headerStack = NSStackView(views: [titleLabel, popup, dedupe, hintLabel])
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

        let panel = NotificationPanel(contentRect: NSRect(x: 0, y: 0, width: 440, height: 360), styleMask: [.borderless], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .fullScreenAuxiliary]
        panel.ignoresMouseEvents = false
        panel.contentView = contentView
        self.window = panel
        self.filterPopup.target = self
        self.filterPopup.action = #selector(filterChanged(_:))
        self.dedupeToggle.target = self
        self.dedupeToggle.action = #selector(dedupeChanged(_:))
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
            NSApp.activate(ignoringOtherApps: true)
            self.window.makeKeyAndOrderFront(nil)
            self.listView.animateIn()
            self.startRefreshTimer()
        }
    }

    func hide() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.stopRefreshTimer()
            self.listView.animateOut { [weak self] in
                self?.window.orderOut(nil)
            }
        }
    }

    func cancel() {
        hide()
    }

    func confirmSelection() {
        guard !items.isEmpty else {
            hide()
            return
        }
        let item = items[selectedIndex]
        store.markRead(item)
        focusNotification(item)
        hide()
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
        if direction == lastAxisDirection, now - lastAxisStep < axisCooldown { return }
        lastAxisDirection = direction
        lastAxisStep = now
        moveSelection(delta: direction)
    }

    private func refreshItems() {
        items = store.items()
        if items.isEmpty {
            selectedIndex = 0
            startIndex = 0
            return
        }
        if selectedIndex >= items.count {
            selectedIndex = max(0, items.count - 1)
        }
    }

    private func updateList() {
        guard !items.isEmpty else {
            listView.update(items: [], selectedIndex: nil, startIndex: 0, store: nil)
            return
        }
        let visible = min(items.count, maxVisibleRows)
        if selectedIndex < startIndex {
            startIndex = selectedIndex
        } else if selectedIndex >= startIndex + visible {
            startIndex = max(0, selectedIndex - visible + 1)
        }
        listHeightConstraint.constant = listView.height(for: visible)
        listView.update(items: items, selectedIndex: selectedIndex, startIndex: startIndex, store: store)
    }

    private func centerWindow() {
        let mousePoint = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.frame.contains(mousePoint) }) ?? NSScreen.main
        guard let screen else { return }
        let screenFrame = screen.visibleFrame
        let size = window.frame.size
        var origin = NSPoint(x: screenFrame.midX - size.width / 2, y: screenFrame.midY - size.height / 2)
        origin.x = max(screenFrame.minX + 12, min(origin.x, screenFrame.maxX - size.width - 12))
        origin.y = max(screenFrame.minY + 12, min(origin.y, screenFrame.maxY - size.height - 12))
        window.setFrameOrigin(origin)
    }

    private func startRefreshTimer() {
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 0.8, repeats: true) { [weak self] _ in
            guard let self else { return }
            let previousCount = self.items.count
            self.refreshItems()
            if self.items.count != previousCount {
                self.updateList()
            }
        }
    }

    private func stopRefreshTimer() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    @objc private func filterChanged(_ sender: NSPopUpButton) {
        let value = sender.selectedItem?.title ?? "Alert"
        store.setFilter(value)
        refreshItems()
        updateList()
    }

    @objc private func dedupeChanged(_ sender: NSButton) {
        store.setDeduplicating(sender.state == .on)
        refreshItems()
        updateList()
    }

    private func focusNotification(_ item: NotificationItem) {
        if let guid = item.sessionGuid, !guid.isEmpty {
            let activate = Process()
            activate.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            activate.arguments = ["-e", "tell application \"iTerm2\" to activate"]
            try? activate.run()
            activate.waitUntilExit()

            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            process.arguments = ["/Users/innoiso/dev/random/MashDeck/scripts/iterm2-focus-session-guid.py", guid]
            try? process.run()
            return
        }

        guard let windowIndex = item.windowIndex,
              let tabIndex = item.tabIndex else {
            return
        }
        let windowNumber = windowIndex + 1
        let tabNumber = tabIndex + 1
        let script = """
        tell application \"iTerm2\"
            activate
            try
                set w to window \(windowNumber)
                set t to tab \(tabNumber) of w
                select t
            end try
        end tell
        """
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]
        try? process.run()
    }
}

final class NotificationPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class NotificationListView: NSView {
    private let stack: NSStackView
    private let emptyLabel: NSTextField
    private var rows: [NotificationRowView] = []
    private let maxVisibleRows: Int
    private let rowSpacing: CGFloat = MashDeckDesign.Spacing.sm

    init(maxVisibleRows: Int) {
        self.maxVisibleRows = maxVisibleRows
        self.stack = NSStackView()
        self.emptyLabel = NSTextField(labelWithString: "No notifications yet")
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
            let row = NotificationRowView()
            row.translatesAutoresizingMaskIntoConstraints = false
            row.heightAnchor.constraint(equalToConstant: NotificationRowView.rowHeight).isActive = true
            rows.append(row)
            stack.addArrangedSubview(row)
        }

        update(items: [], selectedIndex: nil, startIndex: 0, store: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(items: [NotificationItem], selectedIndex: Int?, startIndex: Int, store: NotificationStore?) {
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
                let isRead = store?.isRead(item) ?? false
                row.apply(item: item, selected: isSelected, isRead: isRead)
                row.isHidden = false
            } else {
                row.isHidden = true
            }
        }
    }

    func height(for visibleCount: Int) -> CGFloat {
        let rowsHeight = CGFloat(visibleCount) * NotificationRowView.rowHeight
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

final class NotificationRowView: NSView {
    static let rowHeight: CGFloat = 72

    private let titleField = NSTextField(labelWithString: "")
    private let detailField = NSTextField(labelWithString: "")
    private let flagView = NSView()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = MashDeckDesign.Radius.md
        layer?.cornerCurve = .continuous
        layer?.backgroundColor = NSColor.clear.cgColor

        titleField.font = MashDeckDesign.Typography.title(size: 13)
        titleField.textColor = MashDeckDesign.Colors.textPrimary
        titleField.lineBreakMode = .byWordWrapping
        titleField.maximumNumberOfLines = 2

        detailField.font = MashDeckDesign.Typography.caption(size: 11)
        detailField.textColor = MashDeckDesign.Colors.textMuted
        detailField.lineBreakMode = .byWordWrapping
        detailField.maximumNumberOfLines = 3

        flagView.wantsLayer = true
        flagView.layer?.cornerRadius = 3
        flagView.layer?.cornerCurve = .continuous
        flagView.layer?.backgroundColor = MashDeckDesign.Colors.warning.cgColor
        flagView.translatesAutoresizingMaskIntoConstraints = false

        let stack = NSStackView(views: [titleField, detailField])
        stack.orientation = .vertical
        stack.spacing = 2
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false

        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MashDeckDesign.Spacing.md + 10),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -MashDeckDesign.Spacing.md),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        addSubview(flagView)
        NSLayoutConstraint.activate([
            flagView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MashDeckDesign.Spacing.sm),
            flagView.centerYAnchor.constraint(equalTo: centerYAnchor),
            flagView.widthAnchor.constraint(equalToConstant: 6),
            flagView.heightAnchor.constraint(equalToConstant: 26)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func apply(item: NotificationItem, selected: Bool, isRead: Bool) {
        let titleLine = item.displayTitle
        let parts = [item.guidSuffix, item.locationLine, item.detailLine].filter { !$0.isEmpty }
        let detail = parts.joined(separator: " • ")
        titleField.stringValue = titleLine
        detailField.stringValue = detail
        detailField.isHidden = detail.isEmpty
        updateSelection(selected, isRead: isRead)
    }

    private func updateSelection(_ selected: Bool, isRead: Bool) {
        if selected {
            layer?.backgroundColor = MashDeckDesign.Colors.accent.withAlphaComponent(0.25).cgColor
            titleField.textColor = MashDeckDesign.Colors.textPrimary
            detailField.textColor = MashDeckDesign.Colors.textSecondary
        } else {
            if isRead {
                layer?.backgroundColor = NSColor.clear.cgColor
                titleField.textColor = MashDeckDesign.Colors.textMuted
                detailField.textColor = MashDeckDesign.Colors.textMuted.withAlphaComponent(0.8)
            } else {
                layer?.backgroundColor = MashDeckDesign.Colors.warning.withAlphaComponent(0.16).cgColor
                titleField.textColor = MashDeckDesign.Colors.warning
                detailField.textColor = MashDeckDesign.Colors.textSecondary
            }
        }
        flagView.isHidden = isRead
    }
}
