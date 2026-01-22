import Foundation

final class MappingStore {
    private let defaults: UserDefaults
    private let keyPrefix = "mashdeck.mapping."

    var onChange: (() -> Void)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func action(for input: ControlInput) -> ControlAction {
        if let value = defaults.string(forKey: keyPrefix + input.rawValue),
           let action = ControlAction(rawValue: value) {
            return action
        }
        return defaultMapping[input] ?? .none
    }

    func setAction(_ action: ControlAction, for input: ControlInput) {
        defaults.set(action.rawValue, forKey: keyPrefix + input.rawValue)
        onChange?()
    }

    func resetToDefaults() {
        for input in ControlInput.allCases {
            defaults.removeObject(forKey: keyPrefix + input.rawValue)
        }
        onChange?()
    }

    func mappingSummary() -> [MappingDescriptor] {
        ControlInput.allCases.map { input in
            MappingDescriptor(label: input.label, detail: action(for: input).label)
        }
    }

    private var defaultMapping: [ControlInput: ControlAction] {
        [
            .l2: .spaceLeft,
            .r2: .spaceRight,
            .l1: .ctrlShiftTab,
            .r1: .ctrlTab,
            .x: .cmdTab,
            .y: .optionF1,
            .start: .returnKey,
            .select: .windowCycle,
            .dpadUp: .arrowUp,
            .dpadDown: .arrowDown,
            .rightStickY: .scrollY
        ]
    }
}
