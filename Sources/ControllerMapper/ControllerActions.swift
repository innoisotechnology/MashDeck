import Foundation

enum ControlInput: String, CaseIterable {
    case l2
    case r2
    case l1
    case r1
    case x
    case y
    case start
    case select
    case dpadUp
    case dpadDown
    case rightStickY

    var label: String {
        switch self {
        case .l2: return "L2"
        case .r2: return "R2"
        case .l1: return "L1"
        case .r1: return "R1"
        case .x: return "X"
        case .y: return "Y"
        case .start: return "Start"
        case .select: return "Select"
        case .dpadUp: return "Dpad Up"
        case .dpadDown: return "Dpad Down"
        case .rightStickY: return "Right Stick Y"
        }
    }
}

enum ControlAction: String, CaseIterable {
    case spaceLeft
    case spaceRight
    case ctrlTab
    case ctrlShiftTab
    case cmdTab
    case optionF1
    case returnKey
    case windowCycle
    case arrowUp
    case arrowDown
    case scrollY
    case none

    var label: String {
        switch self {
        case .spaceLeft: return "Ctrl+Left (space left)"
        case .spaceRight: return "Ctrl+Right (space right)"
        case .ctrlTab: return "Ctrl+Tab"
        case .ctrlShiftTab: return "Ctrl+Shift+Tab"
        case .cmdTab: return "Cmd+Tab"
        case .optionF1: return "Option+F1"
        case .returnKey: return "Return"
        case .windowCycle: return "Window cycle (CGS or Ctrl+F4)"
        case .arrowUp: return "Arrow Up"
        case .arrowDown: return "Arrow Down"
        case .scrollY: return "Scroll (variable speed)"
        case .none: return "None"
        }
    }

    static var buttonActions: [ControlAction] {
        [
            .spaceLeft,
            .spaceRight,
            .ctrlTab,
            .ctrlShiftTab,
            .cmdTab,
            .optionF1,
            .returnKey,
            .windowCycle,
            .arrowUp,
            .arrowDown,
            .none
        ]
    }

    static var stickActions: [ControlAction] {
        [.scrollY, .none]
    }
}
