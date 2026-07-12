import AppKit
import GameController

final class MenuBarApp: NSObject {
    private let statusItem: NSStatusItem
    private let mapper: ControllerMapper
    private let mappingStore: MappingStore
    private let menu: NSMenu
    private let statusItemMenu: NSMenuItem
    private let controllerItem: NSMenuItem
    private let menuBarImage: NSImage?
    private var tintedMenuBarImage: NSImage?
    private var lastTintColor: NSColor?
    private var mappingItems: [ControlInput: NSMenuItem] = [:]
    private var profileItems: [MappingProfile: NSMenuItem] = [:]

    private var isEnabled: Bool = true
    private var hasStartedMapper = false
    private var permissionsWindow: PermissionsWindowController?
    private var mappingsWindow: MappingsWindowController?
    private var setupItem: NSMenuItem?
    private var toggleItem: NSMenuItem?
    private var logsWindow: LogWindowController?
    private var controllerNames: [String] = []
    private var updateItem: NSMenuItem?
    private var latestReleaseURL: URL?
    private var didShowUpdateAlert = false
    private var defaultsObserver: Any?

    init(mapper: ControllerMapper, mappingStore: MappingStore) {
        self.mapper = mapper
        self.mappingStore = mappingStore
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        menu = NSMenu()
        statusItemMenu = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        controllerItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        menuBarImage = MenuBarApp.loadMenuBarImage()
        super.init()

        statusItem.button?.title = ""
        statusItem.button?.imagePosition = .imageOnly
        statusItem.button?.image = menuBarImage
        statusItem.button?.image?.isTemplate = true
        statusItem.menu = menu

        statusItemMenu.isEnabled = false
        menu.addItem(statusItemMenu)
        controllerItem.isEnabled = false
        controllerItem.isHidden = true
        menu.addItem(controllerItem)
        menu.addItem(NSMenuItem.separator())

        let toggleItem = NSMenuItem(title: "Disable", action: #selector(toggleEnabled), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)
        self.toggleItem = toggleItem

        let setupItem = NSMenuItem(title: "Permissions…", action: #selector(openSetup), keyEquivalent: "")
        setupItem.target = self
        menu.addItem(setupItem)
        self.setupItem = setupItem

        let configItem = NSMenuItem(title: "Configure Mappings...", action: #selector(openMappingsWindow), keyEquivalent: "")
        configItem.target = self
        menu.addItem(configItem)

        let profilesItem = NSMenuItem(title: "Profiles", action: nil, keyEquivalent: "")
        let profilesMenu = NSMenu()
        for profile in MappingProfile.allCases {
            let item = NSMenuItem(title: profile.displayName, action: #selector(applyProfile(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = profile.rawValue
            profilesMenu.addItem(item)
            profileItems[profile] = item
        }
        profilesItem.submenu = profilesMenu
        menu.addItem(profilesItem)

        let updateItem = NSMenuItem(title: "Check for Updates...", action: #selector(checkForUpdates), keyEquivalent: "")
        updateItem.target = self
        menu.addItem(updateItem)
        self.updateItem = updateItem

        let logsItem = NSMenuItem(title: "Logs...", action: #selector(openLogs), keyEquivalent: "")
        logsItem.target = self
        menu.addItem(logsItem)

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
            self?.refreshProfilesMenu()
        }
        defaultsObserver = DistributedNotificationCenter.default().addObserver(
            forName: ConfigCLI.notificationName,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.mappingStore.notifyExternalChange()
        }

        mapper.onControllersChanged = { [weak self] controllers in
            DispatchQueue.main.async {
                self?.updateControllers(controllers)
            }
        }
        mapper.onEnabledChanged = { [weak self] enabled in
            DispatchQueue.main.async {
                self?.isEnabled = enabled
                self?.toggleItem?.title = enabled ? "Disable" : "Enable"
                self?.updateStatusLine()
            }
        }

        updateStatusLine()
        refreshMappingsMenu()
        refreshProfilesMenu()
    }

    func start() {
        refreshPermissionsAndMaybeStart()
        scheduleMappingsAutomationIfNeeded()
        checkForUpdatesOnLaunch()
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

    @objc private func checkForUpdates() {
        updateItem?.title = "Checking for Updates..."
        UpdateChecker.check { [weak self] result in
            DispatchQueue.main.async {
                self?.handleUpdateCheckResult(result)
            }
        }
    }

    private func updateStatusLine() {
        let permissionsOk = Permissions.accessibilityEnabled() && Permissions.inputMonitoringEnabled()
        let state = permissionsOk ? (isEnabled ? "On" : "Off") : "Needs Permissions"
        statusItemMenu.title = "Status: \(state)"
        statusItem.button?.toolTip = "MashDeck: \(state)"
        let tintColor: NSColor
        if !permissionsOk {
            tintColor = .systemRed
        } else if !controllerNames.isEmpty {
            tintColor = .systemGreen
        } else {
            tintColor = isEnabled ? .labelColor : .secondaryLabelColor
        }

        if menuBarImage != nil {
            statusItem.button?.image = tintedMenuBarImage(for: tintColor)
            statusItem.button?.image?.isTemplate = false
        } else {
            let symbolName: String
            if !permissionsOk {
                symbolName = "bolt.trianglebadge.exclamationmark"
            } else {
                symbolName = isEnabled ? "bolt.circle" : "bolt.slash.circle"
            }
            let symbol = NSImage(systemSymbolName: symbolName, accessibilityDescription: "MashDeck")
            let config = NSImage.SymbolConfiguration(paletteColors: [tintColor])
            statusItem.button?.image = symbol?.withSymbolConfiguration(config)
            statusItem.button?.image?.isTemplate = false
        }
    }

    private func checkForUpdatesOnLaunch() {
        UpdateChecker.check { [weak self] result in
            DispatchQueue.main.async {
                self?.handleUpdateCheckResult(result, showAlert: true)
            }
        }
    }

    private func handleUpdateCheckResult(_ result: Result<UpdateInfo?, Error>, showAlert: Bool = false) {
        switch result {
        case .success(let info):
            guard let info else {
                updateItem?.title = "Check for Updates..."
                updateItem?.action = #selector(checkForUpdates)
                return
            }
            let current = UpdateChecker.currentVersion()
            let updateAvailable = UpdateChecker.isUpdateAvailable(current: current, latestTag: info.tagName)
            if updateAvailable {
                updateItem?.title = "Update Available: \(info.tagName)"
                latestReleaseURL = URL(string: info.htmlUrl)
                updateItem?.action = #selector(openReleasePage)
                if showAlert && !didShowUpdateAlert {
                    didShowUpdateAlert = true
                    let alert = NSAlert()
                    alert.messageText = "Update Available"
                    alert.informativeText = "MashDeck \(info.tagName) is available. You're running \(current)."
                    alert.addButton(withTitle: "Open Release Page")
                    alert.addButton(withTitle: "Later")
                    if alert.runModal() == .alertFirstButtonReturn {
                        openReleasePage()
                    }
                }
            } else {
                updateItem?.title = "You're Up to Date"
                updateItem?.action = #selector(checkForUpdates)
            }
        case .failure:
            updateItem?.title = "Check for Updates..."
            updateItem?.action = #selector(checkForUpdates)
        }
    }

    @objc private func openReleasePage() {
        guard let url = latestReleaseURL else { return }
        NSWorkspace.shared.open(url)
    }

    private func updateControllers(_ controllers: [GCController]) {
        controllerNames = controllers.map { $0.vendorName ?? "Controller" }
        if controllerNames.isEmpty {
            controllerItem.isHidden = true
            controllerItem.title = ""
        } else {
            controllerItem.isHidden = false
            controllerItem.title = "Controller: \(controllerNames.joined(separator: ", "))"
        }
        updateStatusLine()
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
            return
        }

        showPermissionsWindow()
    }

    @objc private func openSetup() {
        showPermissionsWindow()
    }

    @objc private func applyProfile(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? String,
              let profile = MappingProfile(rawValue: rawValue) else {
            return
        }
        profile.apply(defaults: .standard)
        UserDefaults.standard.synchronize()
        mappingStore.notifyExternalChange()
        DistributedNotificationCenter.default().post(name: ConfigCLI.notificationName, object: nil, userInfo: nil)
        AppLog.shared.log("Applied \(profile.displayName) profile", level: .info)
    }

    @objc private func openMappingsWindow() {
        if mappingsWindow == nil {
            mappingsWindow = MappingsWindowController(store: mappingStore)
        }
        mappingsWindow?.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func openMappings(tabIdentifier: String?) {
        openMappingsWindow()
        guard let tabIdentifier else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            self?.mappingsWindow?.selectTab(identifier: tabIdentifier)
        }
    }

    @objc private func openLogs() {
        if logsWindow == nil {
            logsWindow = LogWindowController()
        }
        logsWindow?.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func showPermissionsWindow() {
        if permissionsWindow == nil {
            let window = PermissionsWindowController(
                onReady: { [weak self] in
                    self?.refreshPermissionsAndMaybeStart()
                },
                diagnosticsProvider: { [weak self] in
                    self?.buildDiagnostics() ?? "Diagnostics unavailable."
                },
                openLogsHandler: { [weak self] in
                    self?.openLogs()
                }
            )
            permissionsWindow = window
        }
        permissionsWindow?.showWindow(nil)
        permissionsWindow?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func refreshMappingsMenu() {
        for input in ControlInput.allCases {
            guard let item = mappingItems[input] else { continue }
            let action = mappingStore.action(for: input)
            item.title = "\(input.label): \(action.label)"
        }
    }

    private func refreshProfilesMenu() {
        let currentProfile = MappingProfile.current(defaults: .standard)
        for (profile, item) in profileItems {
            item.state = profile == currentProfile ? .on : .off
        }
    }

    private func scheduleMappingsAutomationIfNeeded() {
        let arguments = CommandLine.arguments
        guard arguments.contains("--open-mappings") else { return }
        let tabIdentifier = value(for: "--open-mappings-tab", in: arguments)
        let delaySeconds = Double(value(for: "--open-mappings-delay", in: arguments) ?? "") ?? 0.3
        DispatchQueue.main.asyncAfter(deadline: .now() + delaySeconds) { [weak self] in
            self?.openMappings(tabIdentifier: tabIdentifier)
        }
    }

    private func value(for flag: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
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

    private func tintedMenuBarImage(for color: NSColor) -> NSImage? {
        if let lastTintColor, lastTintColor.isEqual(color), let tintedMenuBarImage {
            return tintedMenuBarImage
        }
        guard let menuBarImage else { return nil }
        let image = NSImage(size: menuBarImage.size)
        image.lockFocus()
        let rect = NSRect(origin: .zero, size: menuBarImage.size)
        menuBarImage.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
        color.set()
        rect.fill(using: .sourceAtop)
        image.unlockFocus()
        lastTintColor = color
        tintedMenuBarImage = image
        return image
    }

    private static func versionLine() -> String? {
        guard let info = Bundle.main.infoDictionary else { return nil }
        let version = info["CFBundleShortVersionString"] as? String ?? "0.1"
        let build = info["CFBundleVersion"] as? String ?? "1"
        return "Version \(version) (\(build))"
    }

    private func buildDiagnostics() -> String {
        let bundle = Bundle.main
        let version = bundle.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1"
        let build = bundle.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        let bundleId = bundle.bundleIdentifier ?? "unknown"
        let permissionsOk = Permissions.accessibilityEnabled() && Permissions.inputMonitoringEnabled()
        let controllerLine = controllerNames.isEmpty ? "none" : controllerNames.joined(separator: ", ")
        let enabledState = isEnabled ? "enabled" : "disabled"
        let permissionsState = permissionsOk ? "ok" : "missing"
        return """
MashDeck Diagnostics
App Version: \(version) (\(build))
Bundle ID: \(bundleId)
Executable: \(Permissions.executablePath)
Signing Identity: \(Permissions.signingIdentity)
Stable Signing: \(Permissions.hasStableSigningIdentity ? "yes" : "no")
Permissions: \(permissionsState)
Accessibility: \(Permissions.accessibilityEnabled() ? "enabled" : "not enabled")
Input Monitoring: \(Permissions.inputMonitoringEnabled() ? "enabled" : "not enabled")
HID Devices: \(mapper.hidStatusSummary)
Controller(s): \(controllerLine)
Mapper State: \(enabledState)
"""
    }
}
