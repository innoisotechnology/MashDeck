import Foundation

struct ControllerConfig {
    let debug: Bool
    let diagnosticMode: Bool
    let useYabai: Bool
    let useCgs: Bool
    let cgsDesktopsOnly: Bool
    let pollGamepad: Bool

    static func fromArguments(appDefaults: Bool) -> ControllerConfig {
        let arguments = CommandLine.arguments
        func flag(_ name: String) -> Bool {
            arguments.contains(name)
        }
        func resolved(_ name: String, _ disable: String, defaultValue: Bool) -> Bool {
            if flag(disable) { return false }
            if flag(name) { return true }
            return defaultValue
        }
        return ControllerConfig(
            debug: flag("--debug"),
            diagnosticMode: flag("--diagnostic"),
            useYabai: flag("--use-yabai"),
            useCgs: resolved("--use-cgs", "--no-use-cgs", defaultValue: appDefaults),
            cgsDesktopsOnly: resolved("--cgs-desktops-only", "--no-cgs-desktops-only", defaultValue: appDefaults),
            pollGamepad: resolved("--poll-gamepad", "--no-poll-gamepad", defaultValue: appDefaults)
        )
    }
}
