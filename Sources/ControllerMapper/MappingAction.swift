import Foundation

enum MappingAction: Equatable {
    case combo(KeyCombo)
    case spaceLeft
    case spaceRight
    case windowCycle
    case toggleEnabled
    case radialMenu
    case hotCommandsMenu
    case notificationBrowser
    case command(String)
    case insertText(String)
    case mouseMove
    case primaryClick
    case secondaryClick
    case toggleProfile
    case cyclePointerSensitivity
    case scrollY
    case none

    var label: String {
        switch self {
        case .combo(let combo):
            return combo.humanReadable
        case .spaceLeft:
            return "Space left (system)"
        case .spaceRight:
            return "Space right (system)"
        case .windowCycle:
            return "Window cycle (system)"
        case .toggleEnabled:
            return "Toggle Enable/Disable"
        case .radialMenu:
            return "Radial Menu"
        case .hotCommandsMenu:
            return "Hot Commands"
        case .notificationBrowser:
            return "Notification Browser"
        case .command(let command):
            let trimmed = command.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                return "Command"
            }
            let clipped = trimmed.count > 36 ? String(trimmed.prefix(36)) + "…" : trimmed
            return "Command: \(clipped)"
        case .insertText(let text):
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                return "Insert Text"
            }
            let clipped = trimmed.count > 36 ? String(trimmed.prefix(36)) + "…" : trimmed
            return "Insert Text: \(clipped)"
        case .mouseMove:
            return "Move Pointer"
        case .primaryClick:
            return "Primary Click"
        case .secondaryClick:
            return "Secondary Click"
        case .toggleProfile:
            return "Switch Codex / Mouse Mode"
        case .cyclePointerSensitivity:
            return "Cycle Pointer Sensitivity"
        case .scrollY:
            return "Scroll (variable speed)"
        case .none:
            return "None"
        }
    }

    var storageValue: String {
        switch self {
        case .combo(let combo):
            return "combo:\(combo.compactToken)"
        case .spaceLeft:
            return "spaceLeft"
        case .spaceRight:
            return "spaceRight"
        case .windowCycle:
            return "windowCycle"
        case .toggleEnabled:
            return "toggleEnabled"
        case .radialMenu:
            return "radialMenu"
        case .hotCommandsMenu:
            return "hotCommandsMenu"
        case .notificationBrowser:
            return "notificationBrowser"
        case .command(let command):
            return "command:\(Self.encodeCommand(command))"
        case .insertText(let text):
            return "text:\(Self.encodeText(text))"
        case .mouseMove:
            return "mouseMove"
        case .primaryClick:
            return "primaryClick"
        case .secondaryClick:
            return "secondaryClick"
        case .toggleProfile:
            return "toggleProfile"
        case .cyclePointerSensitivity:
            return "cyclePointerSensitivity"
        case .scrollY:
            return "scrollY"
        case .none:
            return "none"
        }
    }

    static func fromStorage(_ value: String?) -> MappingAction? {
        guard let value else { return nil }
        if value == "scrollY" {
            return .scrollY
        }
        if value == "none" {
            return MappingAction.none
        }
        if value.hasPrefix("combo:") {
            let token = String(value.dropFirst("combo:".count))
            if let combo = KeyCombo.fromCompactToken(token) {
                return .combo(combo)
            }
        }
        switch value {
        case "spaceLeft":
            return .spaceLeft
        case "spaceRight":
            return .spaceRight
        case "ctrlTab":
            return .combo(KeyCombo(key: "Tab", modifiers: [.control]))
        case "ctrlShiftTab":
            return .combo(KeyCombo(key: "Tab", modifiers: [.control, .shift]))
        case "cmdTab":
            return .combo(KeyCombo(key: "Tab", modifiers: [.command]))
        case "optionF1":
            return .combo(KeyCombo(key: "F1", modifiers: [.option]))
        case "returnKey":
            return .combo(KeyCombo(key: "Return", modifiers: []))
        case "windowCycle":
            return .windowCycle
        case "toggleEnabled":
            return .toggleEnabled
        case "radialMenu":
            return .radialMenu
        case "hotCommandsMenu":
            return .hotCommandsMenu
        case "notificationBrowser":
            return .notificationBrowser
        case "mouseMove":
            return .mouseMove
        case "primaryClick":
            return .primaryClick
        case "secondaryClick":
            return .secondaryClick
        case "toggleProfile":
            return .toggleProfile
        case "cyclePointerSensitivity":
            return .cyclePointerSensitivity
        default:
            break
        }
        if value.hasPrefix("command:") {
            let token = String(value.dropFirst("command:".count))
            if let command = decodeCommand(token) {
                return .command(command)
            }
        }
        if value.hasPrefix("text:") {
            let token = String(value.dropFirst("text:".count))
            if let text = decodeText(token) {
                return .insertText(text)
            }
        }
        switch value {
        case "arrowUp":
            return .combo(KeyCombo(key: "Arrow Up", modifiers: []))
        case "arrowDown":
            return .combo(KeyCombo(key: "Arrow Down", modifiers: []))
        case "scrollY":
            return MappingAction.scrollY
        case "none":
            return MappingAction.none
        default:
            break
        }
        return nil
    }

    private static func encodeCommand(_ command: String) -> String {
        let data = Data(command.utf8)
        return data.base64EncodedString()
    }

    private static func decodeCommand(_ token: String) -> String? {
        guard let data = Data(base64Encoded: token), let command = String(data: data, encoding: .utf8) else {
            return nil
        }
        return command
    }

    private static func encodeText(_ text: String) -> String {
        let data = Data(text.utf8)
        return data.base64EncodedString()
    }

    private static func decodeText(_ token: String) -> String? {
        guard let data = Data(base64Encoded: token), let text = String(data: data, encoding: .utf8) else {
            return nil
        }
        return text
    }
}
