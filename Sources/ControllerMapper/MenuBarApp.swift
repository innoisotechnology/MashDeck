import AppKit

final class MenuBarApp: NSObject {
    private let statusItem: NSStatusItem
    private let mapper: ControllerMapper
    private let mappingStore: MappingStore
    private let menu: NSMenu
    private let statusItemMenu: NSMenuItem
    private let menuBarImage: NSImage?
    private var mappingItems: [ControlInput: NSMenuItem] = [:]

    private var isEnabled: Bool = true
    private var hasStartedMapper = false
    private var permissionsWindow: PermissionsWindowController?
    private var mappingsWindow: MappingsWindowController?
    private var setupItem: NSMenuItem?

    init(mapper: ControllerMapper, mappingStore: MappingStore) {
        self.mapper = mapper
        self.mappingStore = mappingStore
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        menu = NSMenu()
        statusItemMenu = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        menuBarImage = MenuBarApp.loadMenuBarImage()
        super.init()

        statusItem.button?.title = ""
        statusItem.button?.imagePosition = .imageOnly
        statusItem.button?.image = menuBarImage
        statusItem.button?.image?.isTemplate = true
        statusItem.menu = menu

        statusItemMenu.isEnabled = false
        menu.addItem(statusItemMenu)
        menu.addItem(NSMenuItem.separator())

        let toggleItem = NSMenuItem(title: "Disable", action: #selector(toggleEnabled), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)

        let setupItem = NSMenuItem(title: "Open Setup", action: #selector(openSetup), keyEquivalent: "")
        setupItem.target = self
        menu.addItem(setupItem)
        self.setupItem = setupItem

        let configItem = NSMenuItem(title: "Configure Mappings...", action: #selector(openMappings), keyEquivalent: "")
        configItem.target = self
        menu.addItem(configItem)

        let mappingsItem = NSMenuItem(title: "Mappings", action: nil, keyEquivalent: "")
        mappingsItem.isEnabled = false
        menu.addItem(NSMenuItem.separator())
        menu.addItem(mappingsItem)
        for input in ControlInput.allCases {
            let item = NSMenuItem(title: "", action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
            mappingItems[input] = item
        }

        if let versionLine = MenuBarApp.versionLine() {
            let versionItem = NSMenuItem(title: versionLine, action: nil, keyEquivalent: "")
            versionItem.isEnabled = false
            menu.addItem(NSMenuItem.separator())
            menu.addItem(versionItem)
        }

        menu.addItem(NSMenuItem.separator())
        let quitItem = NSMenuItem(title: "Quit", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        mappingStore.onChange = { [weak self] in
            self?.refreshMappingsMenu()
        }

        updateStatusLine()
        refreshMappingsMenu()
    }

    func start() {
        refreshPermissionsAndMaybeStart()
    }

    @objc private func toggleEnabled(_ sender: NSMenuItem) {
        isEnabled.toggle()
        mapper.setEnabled(isEnabled)
        sender.title = isEnabled ? "Disable" : "Enable"
        updateStatusLine()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    private func updateStatusLine() {
        let permissionsOk = Permissions.accessibilityEnabled() && Permissions.inputMonitoringEnabled()
        let state = permissionsOk ? (isEnabled ? "On" : "Off") : "Needs Permissions"
        statusItemMenu.title = "Status: \(state)"
        statusItem.button?.toolTip = "MashDeck: \(state)"
        if menuBarImage == nil {
            let symbolName: String
            if !permissionsOk {
                symbolName = "bolt.trianglebadge.exclamationmark"
            } else {
                symbolName = isEnabled ? "bolt.circle" : "bolt.slash.circle"
            }
            statusItem.button?.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "MashDeck")
            statusItem.button?.image?.isTemplate = true
        }
        if !permissionsOk {
            statusItem.button?.contentTintColor = .systemRed
        } else {
            statusItem.button?.contentTintColor = isEnabled ? .labelColor : .secondaryLabelColor
        }
    }

    private func refreshPermissionsAndMaybeStart() {
        updateStatusLine()
        let permissionsOk = Permissions.accessibilityEnabled() && Permissions.inputMonitoringEnabled()
        if permissionsOk {
            permissionsWindow?.close()
            permissionsWindow = nil
            if !hasStartedMapper {
                mapper.start()
                hasStartedMapper = true
            }
            setupItem?.isHidden = true
            return
        }
        setupItem?.isHidden = false

        showPermissionsWindow()
    }

    @objc private func openSetup() {
        showPermissionsWindow()
    }

    @objc private func openMappings() {
        if mappingsWindow == nil {
            mappingsWindow = MappingsWindowController(store: mappingStore)
        }
        mappingsWindow?.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func showPermissionsWindow() {
        if permissionsWindow == nil {
            let window = PermissionsWindowController { [weak self] in
                self?.refreshPermissionsAndMaybeStart()
            }
            permissionsWindow = window
        }
        permissionsWindow?.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func refreshMappingsMenu() {
        for input in ControlInput.allCases {
            guard let item = mappingItems[input] else { continue }
            let action = mappingStore.action(for: input)
            item.title = "\(input.label): \(action.label)"
        }
    }

    private static func loadMenuBarImage() -> NSImage? {
        let imageName = "MashDeckMenuBar"
        if let named = NSImage(named: imageName) {
            named.isTemplate = true
            named.size = NSSize(width: 18, height: 18)
            return named
        }
        if let url = Bundle.main.url(forResource: imageName, withExtension: "png"),
           let image = NSImage(contentsOf: url) {
            image.isTemplate = true
            image.size = NSSize(width: 18, height: 18)
            return image
        }
        return nil
    }

    private static func versionLine() -> String? {
        guard let info = Bundle.main.infoDictionary else { return nil }
        let version = info["CFBundleShortVersionString"] as? String ?? "0.1"
        let build = info["CFBundleVersion"] as? String ?? "1"
        return "Version \(version) (\(build))"
    }
}
