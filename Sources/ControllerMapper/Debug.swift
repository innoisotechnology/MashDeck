import Foundation
import GameController

final class ElementNameResolver {
    private var names: [ObjectIdentifier: String] = [:]

    func update(from profile: GCPhysicalInputProfile) {
        names = profile.elements.reduce(into: [:]) { result, entry in
            result[ObjectIdentifier(entry.value)] = entry.key
        }
    }

    func name(for element: GCControllerElement) -> String {
        return names[ObjectIdentifier(element)] ?? element.debugName
    }
}

extension GCControllerElement {
    var debugName: String {
        if self is GCControllerButtonInput { return "button" }
        if self is GCControllerAxisInput { return "axis" }
        if self is GCControllerDirectionPad { return "dpad" }
        return String(describing: type(of: self))
    }

    var debugValue: String {
        if let button = self as? GCControllerButtonInput {
            return "pressed=\(button.isPressed) value=\(button.value)"
        }
        if let axis = self as? GCControllerAxisInput {
            return "value=\(axis.value)"
        }
        if let direction = self as? GCControllerDirectionPad {
            return "x=\(direction.xAxis.value) y=\(direction.yAxis.value)"
        }
        return "n/a"
    }
}
