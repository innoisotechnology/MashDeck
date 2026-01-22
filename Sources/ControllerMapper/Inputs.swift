import Foundation

struct ReleaseGate {
    private var wasPressed = false

    mutating func fired(pressed: Bool, value: Float, threshold: Float = 0.5) -> Bool {
        if pressed || value > threshold {
            wasPressed = true
            return false
        }
        if wasPressed {
            wasPressed = false
            return true
        }
        return false
    }
}
