import Foundation

struct MappingDescriptor {
    let label: String
    let detail: String
}

enum ControllerMappings {
    static let descriptors: [MappingDescriptor] = [
        MappingDescriptor(label: "L2", detail: "Ctrl+Left (space left)"),
        MappingDescriptor(label: "R2", detail: "Ctrl+Right (space right)"),
        MappingDescriptor(label: "L1", detail: "Ctrl+Shift+Tab"),
        MappingDescriptor(label: "R1", detail: "Ctrl+Tab"),
        MappingDescriptor(label: "X", detail: "Cmd+Tab"),
        MappingDescriptor(label: "Y", detail: "Option+F1"),
        MappingDescriptor(label: "Start", detail: "Return"),
        MappingDescriptor(label: "Select", detail: "Window cycle (CGS or Ctrl+F4)"),
        MappingDescriptor(label: "Dpad Up", detail: "Arrow Up (on release)"),
        MappingDescriptor(label: "Dpad Down", detail: "Arrow Down (on release)"),
        MappingDescriptor(label: "Right Stick Y", detail: "Scroll (variable speed)")
    ]
}
