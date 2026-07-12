import Foundation

enum ControlInput: String, CaseIterable, Codable {
    case a
    case b
    case l2
    case r2
    case l1
    case r1
    case l3
    case r3
    case x
    case y
    case start
    case select
    case dpadUp
    case dpadDown
    case dpadLeft
    case dpadRight
    case leftStickY
    case rightStickY

    var label: String {
        switch self {
        case .a: return "A"
        case .b: return "B"
        case .l2: return "L2"
        case .r2: return "R2"
        case .l1: return "L1"
        case .r1: return "R1"
        case .l3: return "L3"
        case .r3: return "R3"
        case .x: return "X"
        case .y: return "Y"
        case .start: return "Start"
        case .select: return "Select"
        case .dpadUp: return "Dpad Up"
        case .dpadDown: return "Dpad Down"
        case .dpadLeft: return "Dpad Left"
        case .dpadRight: return "Dpad Right"
        case .leftStickY: return "Left Stick Y"
        case .rightStickY: return "Right Stick Y"
        }
    }
}
