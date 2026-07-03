import Foundation

enum KeyModifier: String, CaseIterable {
    case control
    case option
    case command
    case shift

    static let displayOrder: [KeyModifier] = [.control, .option, .command, .shift]

    var displayName: String {
        switch self {
        case .control:
            return "Control"
        case .option:
            return "Option"
        case .command:
            return "Command"
        case .shift:
            return "Shift"
        }
    }

    var symbol: String {
        switch self {
        case .control:
            return "\u{2303}"
        case .option:
            return "\u{2325}"
        case .command:
            return "\u{2318}"
        case .shift:
            return "\u{21E7}"
        }
    }

    var compactToken: String {
        switch self {
        case .control:
            return "C"
        case .option:
            return "O"
        case .command:
            return "M"
        case .shift:
            return "S"
        }
    }

}

struct KeyCombo: Equatable {
    let key: String
    let modifiers: Set<KeyModifier>

    init(key: String, modifiers: [KeyModifier]) {
        self.key = key
        self.modifiers = Set(modifiers)
    }

    var humanReadable: String {
        let tokens = orderedModifiers.map { $0.displayName }
        let keyToken = Self.normalizeKey(key)
        if tokens.isEmpty {
            return keyToken
        }
        return (tokens + [keyToken]).joined(separator: "-")
    }

    var symbols: String {
        let modifierSymbols = orderedModifiers.map { $0.symbol }.joined()
        let keyToken = Self.normalizeKey(key)
        if modifierSymbols.isEmpty {
            return keyToken
        }
        return modifierSymbols + keyToken
    }

    var compactToken: String {
        let tokens = orderedModifiers.map { $0.compactToken }
        let keyToken = Self.normalizeKey(key)
        if tokens.isEmpty {
            return keyToken
        }
        return "\(tokens.joined(separator: "-")):\(keyToken)"
    }

    static func fromCompactToken(_ compact: String) -> KeyCombo? {
        let trimmed = compact.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let parts = trimmed.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        let modifierPart = parts.count == 2 ? String(parts[0]) : ""
        let keyPart = parts.count == 2 ? String(parts[1]) : String(parts[0])
        let normalizedKey = normalizeKey(keyPart)
        guard isValidKeyToken(normalizedKey) else { return nil }

        var modifiers: [KeyModifier] = []
        let modifierTokens = modifierPart.split(separator: "-", omittingEmptySubsequences: true)
        for token in modifierTokens {
            switch token.uppercased() {
            case "C":
                modifiers.append(.control)
            case "O":
                modifiers.append(.option)
            case "M":
                modifiers.append(.command)
            case "S":
                modifiers.append(.shift)
            default:
                return nil
            }
        }

        return KeyCombo(key: normalizedKey, modifiers: modifiers)
    }

    static let jsonSchema: String = """
    {
      "$schema": "https://json-schema.org/draft/2020-12/schema",
      "$id": "https://example.com/schemas/key-combo.json",
      "title": "KeyCombo",
      "type": "object",
      "additionalProperties": false,
      "required": ["key", "modifiers"],
      "properties": {
        "key": {
          "type": "string",
          "minLength": 1,
          "description": "Primary key token (examples: A-Z, 0-9, F1-F20, or named keys like Tab/Return/Arrow Up)."
        },
        "modifiers": {
          "type": "array",
          "items": {
            "type": "string",
            "enum": ["ctrl", "opt", "cmd", "shift"]
          },
          "uniqueItems": true
        },
        "human": {
          "type": "string",
          "description": "Optional cached human-readable string."
        },
        "symbol": {
          "type": "string",
          "description": "Optional cached symbol string."
        },
        "compact": {
          "type": "string",
          "description": "Optional cached compact token string."
        }
      }
    }
    """

    static func isValidKeyToken(_ raw: String) -> Bool {
        let normalized = normalizeKey(raw)
        if normalized.count == 1 {
            let scalar = normalized.unicodeScalars.first
            if let scalar, CharacterSet.uppercaseLetters.contains(scalar) || CharacterSet.decimalDigits.contains(scalar) || punctuationKeys.contains(normalized) {
                return true
            }
        }

        if namedKeyMap[normalized.lowercased()] != nil || namedKeyValues.contains(normalized) {
            return true
        }

        if normalized.hasPrefix("F") {
            let numberPart = normalized.dropFirst()
            if let number = Int(numberPart), (1...20).contains(number) {
                return true
            }
        }

        return false
    }

    private var orderedModifiers: [KeyModifier] {
        KeyModifier.displayOrder.filter { modifiers.contains($0) }
    }

    func matches(key: String, modifiers: Set<KeyModifier>) -> Bool {
        return Self.normalizeKey(self.key) == Self.normalizeKey(key) && self.modifiers == modifiers
    }

    static func normalizeKey(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed == "~" {
            return "`"
        }
        if trimmed == "|" {
            return "\\"
        }
        if trimmed == "`" || trimmed == "\\" {
            return trimmed
        }
        if trimmed.count == 1 {
            return trimmed.uppercased()
        }
        let lower = trimmed.lowercased()
        if let named = namedKeyMap[lower] {
            return named
        }
        if lower.hasPrefix("f") {
            let numberPart = lower.dropFirst()
            if let number = Int(numberPart), (1...20).contains(number) {
                return "F\(number)"
            }
        }
        return trimmed
    }

    private static let namedKeyMap: [String: String] = [
        "`": "`",
        "~": "`",
        "grave": "`",
        "backtick": "`",
        "\\": "\\",
        "|": "\\",
        "backslash": "\\",
        "pipe": "\\",
        "tab": "Tab",
        "return": "Return",
        "enter": "Return",
        "escape": "Escape",
        "esc": "Escape",
        "space": "Space",
        "delete": "Delete",
        "backspace": "Delete",
        "forward delete": "Forward Delete",
        "forwarddelete": "Forward Delete",
        "home": "Home",
        "end": "End",
        "page up": "Page Up",
        "pageup": "Page Up",
        "page down": "Page Down",
        "pagedown": "Page Down",
        "arrow up": "Arrow Up",
        "arrow down": "Arrow Down",
        "arrow left": "Arrow Left",
        "arrow right": "Arrow Right",
        "up": "Arrow Up",
        "down": "Arrow Down",
        "left": "Arrow Left",
        "right": "Arrow Right"
    ]

    private static let punctuationKeys: Set<String> = [
        "=", "-", "[", "]", ",", ".", "/", ";", "'"
    ]

    private static let namedKeyValues: Set<String> = Set(namedKeyMap.values)
}
