import ApplicationServices

struct KeyCodeResolver {
    static func keyCode(for key: String) -> CGKeyCode? {
        let normalized = KeyCombo.normalizeKey(key)
        if let code = keyCodeMap[normalized] {
            return code
        }
        return nil
    }

    static func modifierKeyCodes(for modifiers: Set<KeyModifier>) -> [CGKeyCode] {
        var codes: [CGKeyCode] = []
        for modifier in KeyModifier.displayOrder {
            guard modifiers.contains(modifier) else { continue }
            switch modifier {
            case .control:
                codes.append(59)
            case .option:
                codes.append(58)
            case .command:
                codes.append(55)
            case .shift:
                codes.append(56)
            }
        }
        return codes
    }

    private static let keyCodeMap: [String: CGKeyCode] = {
        var map: [String: CGKeyCode] = [
            "A": 0,
            "S": 1,
            "D": 2,
            "F": 3,
            "H": 4,
            "G": 5,
            "Z": 6,
            "X": 7,
            "C": 8,
            "V": 9,
            "B": 11,
            "Q": 12,
            "W": 13,
            "E": 14,
            "R": 15,
            "Y": 16,
            "T": 17,
            "1": 18,
            "2": 19,
            "3": 20,
            "4": 21,
            "6": 22,
            "5": 23,
            "9": 25,
            "7": 26,
            "-": 27,
            "8": 28,
            "0": 29,
            "]": 30,
            "O": 31,
            "U": 32,
            "[": 33,
            "I": 34,
            "P": 35,
            "`": 50,
            "\\": 42,
            "L": 37,
            "J": 38,
            "'": 39,
            "K": 40,
            ";": 41,
            ",": 43,
            "/": 44,
            "N": 45,
            "M": 46,
            ".": 47,
            "Tab": 48,
            "Space": 49,
            "=": 24,
            "Return": 36,
            "Escape": 53,
            "Delete": 51,
            "Forward Delete": 117,
            "Home": 115,
            "End": 119,
            "Page Up": 116,
            "Page Down": 121,
            "Arrow Left": 123,
            "Arrow Right": 124,
            "Arrow Down": 125,
            "Arrow Up": 126
        ]

        let functionKeyCodes: [String: CGKeyCode] = [
            "F1": 122,
            "F2": 120,
            "F3": 99,
            "F4": 118,
            "F5": 96,
            "F6": 97,
            "F7": 98,
            "F8": 100,
            "F9": 101,
            "F10": 109,
            "F11": 103,
            "F12": 111,
            "F13": 105,
            "F14": 107,
            "F15": 113,
            "F16": 106,
            "F17": 64,
            "F18": 79,
            "F19": 80,
            "F20": 90
        ]

        for (key, code) in functionKeyCodes {
            map[key] = code
        }

        return map
    }()
}
