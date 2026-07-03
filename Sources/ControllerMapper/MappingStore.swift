import Foundation

final class MappingStore {
    private let defaults: UserDefaults
    private let keyPrefix = "mashdeck.mapping."

    var onChange: (() -> Void)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func action(for input: ControlInput) -> MappingAction {
        let storedValue = defaults.string(forKey: keyPrefix + input.rawValue)
        if let action = MappingAction.fromStorage(storedValue) {
            return action
        }
        return defaultMapping[input] ?? .none
    }

    func setAction(_ action: MappingAction, for input: ControlInput) {
        defaults.set(action.storageValue, forKey: keyPrefix + input.rawValue)
        onChange?()
    }

    func setActions(_ actions: [ControlInput: MappingAction]) {
        for (input, action) in actions {
            defaults.set(action.storageValue, forKey: keyPrefix + input.rawValue)
        }
        onChange?()
    }

    func resetToDefaults() {
        for input in ControlInput.allCases {
            defaults.removeObject(forKey: keyPrefix + input.rawValue)
        }
        onChange?()
    }

    func notifyExternalChange() {
        onChange?()
    }

    func mappingSummary() -> [MappingDescriptor] {
        ControlInput.allCases.map { input in
            MappingDescriptor(label: input.label, detail: action(for: input).label)
        }
    }

    func exportMappings(to url: URL) throws {
        var payload: [String: String] = [:]
        for input in ControlInput.allCases {
            payload[input.rawValue] = action(for: input).storageValue
        }
        let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: url, options: [.atomic])
    }

    func loadMappings(from url: URL) throws -> [ControlInput: MappingAction] {
        let data = try Data(contentsOf: url)
        let object = try JSONSerialization.jsonObject(with: data, options: [])
        guard let dict = object as? [String: String] else {
            throw NSError(domain: "MashDeck", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid mappings file."])
        }
        var result: [ControlInput: MappingAction] = [:]
        for (key, value) in dict {
            guard let input = ControlInput(rawValue: key) else { continue }
            if let action = MappingAction.fromStorage(value) {
                result[input] = action
            }
        }
        return result
    }

    private var defaultMapping: [ControlInput: MappingAction] {
        [
            .a: .none,
            .b: .none,
            .l2: .spaceLeft,
            .r2: .spaceRight,
            .l1: .combo(KeyCombo(key: "Tab", modifiers: [.control, .shift])),
            .r1: .combo(KeyCombo(key: "Tab", modifiers: [.control])),
            .l3: .none,
            .r3: .none,
            .x: .combo(KeyCombo(key: "Tab", modifiers: [.command])),
            .y: .combo(KeyCombo(key: "F1", modifiers: [.option])),
            .start: .combo(KeyCombo(key: "Return", modifiers: [])),
            .select: .windowCycle,
            .dpadUp: .combo(KeyCombo(key: "Arrow Up", modifiers: [])),
            .dpadDown: .combo(KeyCombo(key: "Arrow Down", modifiers: [])),
            .dpadLeft: .combo(KeyCombo(key: "Arrow Left", modifiers: [])),
            .dpadRight: .combo(KeyCombo(key: "Arrow Right", modifiers: [])),
            .leftStickY: .none,
            .rightStickY: .scrollY
        ]
    }

    func defaultAction(for input: ControlInput) -> MappingAction {
        defaultMapping[input] ?? .none
    }
}
