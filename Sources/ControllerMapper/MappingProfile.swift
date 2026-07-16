import AppKit
import Foundation

private struct RadialProfileItem {
    let direction: RadialDirection
    let label: String
    let icon: String
    let color: NSColor
    let action: MappingAction

    init(_ direction: RadialDirection, label: String, icon: String, color: NSColor, action: MappingAction) {
        self.direction = direction
        self.label = label
        self.icon = icon
        self.color = color
        self.action = action
    }
}

enum MappingProfile: String, CaseIterable {
    case codex
    case mouse

    static let currentProfileKey = "mashdeck.profile.current"

    var displayName: String {
        switch self {
        case .codex:
            return "Codex"
        case .mouse:
            return "Mouse Mode"
        }
    }

    var summary: String {
        switch self {
        case .codex:
            return "Default Codex desktop shortcuts"
        case .mouse:
            return "Sticks move the pointer; triggers click"
        }
    }

    var listingLine: String {
        "\(rawValue)\t\(displayName) - \(summary)"
    }

    static func named(_ raw: String) -> MappingProfile? {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: " ", with: "")
            .lowercased()
        switch normalized {
        case "codex", "codexapp":
            return .codex
        case "mouse", "mousemode", "pointer":
            return .mouse
        default:
            return nil
        }
    }

    static func current(defaults: UserDefaults = .standard) -> MappingProfile? {
        if let stored = defaults.string(forKey: currentProfileKey),
           let profile = MappingProfile(rawValue: stored),
           profile.matches(defaults: defaults) {
            return profile
        }
        return allCases.first { $0.matches(defaults: defaults) }
    }

    func apply(defaults: UserDefaults = .standard) {
        let mappingStore = MappingStore(defaults: defaults)
        let radialStore = RadialMenuStore(defaults: defaults)
        let hotStore = HotCommandStore(defaults: defaults)

        mappingStore.setActions(mappings)
        radialStore.setActions(radialActions)
        radialStore.setLabels(radialLabels)
        radialStore.setIcons(radialIcons)
        radialStore.setColors(radialColors)
        radialStore.setImagePaths(radialImagePaths)
        hotStore.setItems(hotCommands)
        defaults.set(rawValue, forKey: Self.currentProfileKey)
    }

    func matches(defaults: UserDefaults = .standard) -> Bool {
        let mappingStore = MappingStore(defaults: defaults)
        let radialStore = RadialMenuStore(defaults: defaults)
        let hotStore = HotCommandStore(defaults: defaults)

        for input in ControlInput.allCases {
            guard mappingStore.action(for: input) == mappings[input] else {
                return false
            }
        }

        for direction in RadialDirection.allCases {
            guard radialStore.action(for: direction) == radialActions[direction],
                  radialStore.label(for: direction) == radialLabels[direction],
                  radialStore.icon(for: direction) == radialIcons[direction],
                  (radialStore.color(for: direction)?.hexString ?? "") == (radialColors[direction]?.hexString ?? ""),
                  (radialStore.imagePath(for: direction) ?? "") == (radialImagePaths[direction] ?? "") else {
                return false
            }
        }

        return hotStore.items() == hotCommands
    }

    private var mappings: [ControlInput: MappingAction] {
        switch self {
        case .codex:
            return [
                .a: combo("K", [.command]),
                .b: combo("B", [.command]),
                .x: combo("J", [.command]),
                .y: combo("F20", []),
                .l2: combo("[", [.command]),
                .r2: combo("]", [.command]),
                .l1: combo("[", [.command, .shift]),
                .r1: combo("]", [.command, .shift]),
                .l3: .radialMenu,
                .r3: .toggleProfile,
                .start: combo("Return", []),
                .select: .hotCommandsMenu,
                .dpadUp: combo("G", [.command]),
                .dpadDown: combo("F", [.command]),
                .dpadLeft: combo("B", [.command, .option]),
                .dpadRight: combo("L", [.control]),
                .leftStickY: .scrollY,
                .rightStickY: .scrollY
            ]
        case .mouse:
            return [
                .a: .none,
                .b: .none,
                .x: .none,
                .y: .none,
                .l2: .primaryClick,
                .r2: .secondaryClick,
                .l1: .none,
                .r1: .none,
                .l3: .none,
                .r3: .toggleProfile,
                .start: .none,
                .select: .cyclePointerSensitivity,
                .dpadUp: .none,
                .dpadDown: .none,
                .dpadLeft: .none,
                .dpadRight: .none,
                .leftStickY: .mouseMove,
                .rightStickY: .mouseMove
            ]
        }
    }

    private var hotCommands: [HotCommandItem] {
        switch self {
        case .codex, .mouse:
            return [
                HotCommandItem(label: "Command Menu", action: combo("K", [.command])),
                HotCommandItem(label: "Settings", action: combo(",", [.command])),
                HotCommandItem(label: "Keyboard Shortcuts", action: combo("/", [.command])),
                HotCommandItem(label: "Open Folder", action: combo("O", [.command])),
                HotCommandItem(label: "Navigate Back", action: combo("[", [.command])),
                HotCommandItem(label: "Navigate Forward", action: combo("]", [.command])),
                HotCommandItem(label: "Increase Font Size", action: combo("=", [.command])),
                HotCommandItem(label: "Decrease Font Size", action: combo("-", [.command])),
                HotCommandItem(label: "Toggle Sidebar", action: combo("B", [.command])),
                HotCommandItem(label: "Toggle Diff Panel", action: combo("B", [.command, .option])),
                HotCommandItem(label: "Toggle Terminal", action: combo("J", [.command])),
                HotCommandItem(label: "Clear Terminal", action: combo("L", [.control])),
                HotCommandItem(label: "New Thread", action: combo("N", [.command])),
                HotCommandItem(label: "Search Threads", action: combo("G", [.command])),
                HotCommandItem(label: "Find In Thread", action: combo("F", [.command])),
                HotCommandItem(label: "Previous Thread", action: combo("[", [.command, .shift])),
                HotCommandItem(label: "Next Thread", action: combo("]", [.command, .shift])),
                HotCommandItem(label: "Dictation", action: combo("F20", []))
            ]
        }
    }

    private var radialItems: [RadialProfileItem] {
        switch self {
        case .codex, .mouse:
            return [
                RadialProfileItem(.north, label: "Command", icon: "K", color: .systemBlue, action: combo("K", [.command])),
                RadialProfileItem(.northEast, label: "New Thread", icon: "N", color: .systemMint, action: combo("N", [.command])),
                RadialProfileItem(.east, label: "Search", icon: "G", color: .systemTeal, action: combo("G", [.command])),
                RadialProfileItem(.southEast, label: "Find", icon: "F", color: .systemCyan, action: combo("F", [.command])),
                RadialProfileItem(.south, label: "Terminal", icon: "J", color: .systemPurple, action: combo("J", [.command])),
                RadialProfileItem(.southWest, label: "Diff", icon: "D", color: .systemOrange, action: combo("B", [.command, .option])),
                RadialProfileItem(.west, label: "Sidebar", icon: "B", color: .systemGreen, action: combo("B", [.command])),
                RadialProfileItem(.northWest, label: "Dictate", icon: "F20", color: .systemPink, action: combo("F20", []))
            ]
        }
    }

    private var radialActions: [RadialDirection: MappingAction] {
        Dictionary(uniqueKeysWithValues: radialItems.map { ($0.direction, $0.action) })
    }

    private var radialLabels: [RadialDirection: String] {
        Dictionary(uniqueKeysWithValues: radialItems.map { ($0.direction, $0.label) })
    }

    private var radialIcons: [RadialDirection: String] {
        Dictionary(uniqueKeysWithValues: radialItems.map { ($0.direction, $0.icon) })
    }

    private var radialColors: [RadialDirection: NSColor] {
        Dictionary(uniqueKeysWithValues: radialItems.map { ($0.direction, $0.color) })
    }

    private var radialImagePaths: [RadialDirection: String] {
        Dictionary(uniqueKeysWithValues: radialItems.map { ($0.direction, "") })
    }

    private func combo(_ key: String, _ modifiers: [KeyModifier]) -> MappingAction {
        .combo(KeyCombo(key: key, modifiers: modifiers))
    }
}
