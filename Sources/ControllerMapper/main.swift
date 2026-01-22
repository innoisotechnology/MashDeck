import Foundation
import GameController
import ApplicationServices
import AppKit
import Darwin

final class SkyLight {
    typealias CGSConnectionID = UInt32
    typealias CGSSpaceID = UInt64

    private typealias CGSMainConnectionIDFunc = @convention(c) () -> CGSConnectionID
    private typealias CGSCopyManagedDisplaySpacesFunc = @convention(c) (CGSConnectionID) -> CFArray
    private typealias CGSManagedDisplaySetCurrentSpaceFunc = @convention(c) (CGSConnectionID, CFString, CGSSpaceID) -> Void
    private typealias CGSManagedDisplayGetCurrentSpaceFunc = @convention(c) (CGSConnectionID, CFString) -> CGSSpaceID
    private typealias CGSCopySpacesForWindowsFunc = @convention(c) (CGSConnectionID, Int, CFArray) -> CFArray?
    private typealias CGSOrderWindowFunc = @convention(c) (CGSConnectionID, CGWindowID, Int32, CGWindowID) -> Void

    private let handle: UnsafeMutableRawPointer?
    private let mainConnectionID: CGSMainConnectionIDFunc?
    private let copyManagedDisplaySpaces: CGSCopyManagedDisplaySpacesFunc?
    private let setCurrentSpace: CGSManagedDisplaySetCurrentSpaceFunc?
    private let getCurrentSpace: CGSManagedDisplayGetCurrentSpaceFunc?
    private let copySpacesForWindows: CGSCopySpacesForWindowsFunc?
    private let orderWindow: CGSOrderWindowFunc?

    init() {
        handle = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)
        mainConnectionID = SkyLight.loadSymbol(handle, "CGSMainConnectionID", CGSMainConnectionIDFunc.self)
        copyManagedDisplaySpaces = SkyLight.loadSymbol(handle, "CGSCopyManagedDisplaySpaces", CGSCopyManagedDisplaySpacesFunc.self)
        setCurrentSpace = SkyLight.loadSymbol(handle, "CGSManagedDisplaySetCurrentSpace", CGSManagedDisplaySetCurrentSpaceFunc.self)
        getCurrentSpace = SkyLight.loadSymbol(handle, "CGSManagedDisplayGetCurrentSpace", CGSManagedDisplayGetCurrentSpaceFunc.self)
        copySpacesForWindows = SkyLight.loadSymbol(handle, "CGSCopySpacesForWindows", CGSCopySpacesForWindowsFunc.self)
        orderWindow = SkyLight.loadSymbol(handle, "CGSOrderWindow", CGSOrderWindowFunc.self)
    }

    func switchSpace(direction: String, desktopsOnly: Bool, debug: Bool) -> Bool {
        guard let mainConnectionID,
              let copyManagedDisplaySpaces,
              let setCurrentSpace,
              let getCurrentSpace
        else {
            if debug {
                print("CGS unavailable; missing symbols.")
            }
            return false
        }

        guard let displayUUID = mainDisplayUUID() else {
            if debug {
                print("CGS failed to get display UUID.")
            }
            return false
        }

        let conn = mainConnectionID()
        guard let spacesInfo = copyManagedDisplaySpaces(conn) as? [[String: Any]] else {
            if debug {
                print("CGS failed to read managed display spaces.")
            }
            return false
        }

        guard let displayInfo = spacesInfo.first(where: {
            ($0["Display Identifier"] as? String) == displayUUID
        }) else {
            if debug {
                print("CGS display info not found for UUID.")
            }
            return false
        }

        guard let spaces = displayInfo["Spaces"] as? [[String: Any]] else {
            if debug {
                print("CGS spaces list not found.")
            }
            return false
        }

        let filteredSpaces: [[String: Any]]
        if desktopsOnly {
            filteredSpaces = spaces.filter { spaceType(from: $0) == 0 }
        } else {
            filteredSpaces = spaces
        }

        let current = getCurrentSpace(conn, displayUUID as CFString)
        let spaceIDs = filteredSpaces.compactMap { spaceID(from: $0) }
        if debug {
            print("CGS current space: \(current)")
            print("CGS space types: \(filteredSpaces.compactMap { spaceType(from: $0) })")
            print("CGS spaces: \(spaceIDs)")
        }

        guard let currentIndex = spaceIDs.firstIndex(of: current) else {
            if debug {
                print("CGS current space not found in list.")
            }
            return false
        }

        if spaceIDs.count < 2 {
            if debug {
                print("CGS only one space available.")
            }
            return false
        }

        var targetIndex = direction == "next" ? currentIndex + 1 : currentIndex - 1
        if targetIndex < 0 {
            targetIndex = spaceIDs.count - 1
        } else if targetIndex >= spaceIDs.count {
            targetIndex = 0
        }
        if debug {
            print("CGS target index \(targetIndex) of \(spaceIDs.count)")
        }

        setCurrentSpace(conn, displayUUID as CFString, spaceIDs[targetIndex])
        return true
    }

    func focusNextWindowInCurrentSpace(debug: Bool) -> Bool {
        guard let mainConnectionID,
              let getCurrentSpace,
              let copySpacesForWindows,
              let orderWindow
        else {
            if debug {
                print("CGS window focus unavailable; missing symbols.")
            }
            return false
        }

        guard let displayUUID = mainDisplayUUID() else {
            if debug {
                print("CGS failed to get display UUID.")
            }
            return false
        }

        let conn = mainConnectionID()
        let currentSpace = getCurrentSpace(conn, displayUUID as CFString)

        guard let windowInfoList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            if debug {
                print("CGS failed to read window list.")
            }
            return false
        }

        let candidates = windowInfoList.compactMap { info -> WindowEntry? in
            guard let windowID = info[kCGWindowNumber as String] as? CGWindowID else { return nil }
            guard let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t else { return nil }
            let layer = info[kCGWindowLayer as String] as? Int ?? 0
            let alpha = info[kCGWindowAlpha as String] as? Double ?? 1.0
            let ownerName = info[kCGWindowOwnerName as String] as? String ?? "Unknown"
            let title = info[kCGWindowName as String] as? String ?? ""

            guard layer == 0, alpha > 0.0 else { return nil }
            if ownerName == "Window Server" { return nil }
            return WindowEntry(id: windowID, pid: ownerPID, owner: ownerName, title: title)
        }

        if candidates.isEmpty {
            if debug {
                print("CGS no window candidates found.")
            }
            return false
        }

        let windowIDs = candidates.map { NSNumber(value: $0.id) } as CFArray
        guard let spacesForWindows = copySpacesForWindows(conn, 0x7, windowIDs) as? [NSArray] else {
            if debug {
                print("CGS failed to map windows to spaces.")
            }
            return false
        }

        var windowsInSpace: [WindowEntry] = []
        for (index, spaces) in spacesForWindows.enumerated() {
            let matchesCurrent = spaces.contains { space in
                if let spaceID = space as? NSNumber {
                    return spaceID.uint64Value == currentSpace
                }
                return false
            }
            if matchesCurrent {
                windowsInSpace.append(candidates[index])
            }
        }

        if debug {
            print("CGS windows in space \(currentSpace):")
            for (idx, window) in windowsInSpace.enumerated() {
                let title = window.title.isEmpty ? "(untitled)" : window.title
                print("  [\(idx)] id=\(window.id) pid=\(window.pid) owner=\(window.owner) title=\(title)")
            }
        }

        guard windowsInSpace.count > 1 else {
            if debug {
                print("CGS only one window in space.")
            }
            return false
        }

        let currentWindowID = windowsInSpace[0].id
        guard let currentIndex = windowsInSpace.firstIndex(where: { $0.id == currentWindowID }) else {
            return false
        }

        let nextIndex = (currentIndex + 1) % windowsInSpace.count
        let nextWindow = windowsInSpace[nextIndex]

        if let app = NSRunningApplication(processIdentifier: nextWindow.pid) {
            _ = app.activate(options: [.activateIgnoringOtherApps, .activateAllWindows])
        }
        orderWindow(conn, nextWindow.id, 1, 0)
        return true
    }

    private func mainDisplayUUID() -> String? {
        let displayID = CGMainDisplayID()
        guard let uuidRef = CGDisplayCreateUUIDFromDisplayID(displayID) else { return nil }
        let uuid = uuidRef.takeRetainedValue()
        return CFUUIDCreateString(nil, uuid) as String
    }

    private func spaceID(from info: [String: Any]) -> CGSSpaceID? {
        if let id = info["id64"] as? UInt64 { return id }
        if let id = info["id64"] as? Int { return UInt64(id) }
        if let id = info["id"] as? UInt64 { return id }
        if let id = info["id"] as? Int { return UInt64(id) }
        return nil
    }

    private func spaceType(from info: [String: Any]) -> Int? {
        return info["type"] as? Int
    }

    private static func loadSymbol<T>(_ handle: UnsafeMutableRawPointer?, _ symbol: String, _ type: T.Type) -> T? {
        guard let handle, let sym = dlsym(handle, symbol) else { return nil }
        return unsafeBitCast(sym, to: type)
    }
}

private struct WindowEntry {
    let id: CGWindowID
    let pid: pid_t
    let owner: String
    let title: String
}

final class ControllerMapper {
    private var controllers: [GCController] = []
    private var gamepads: [GCExtendedGamepad] = []
    private var elementNames: [ObjectIdentifier: String] = [:]
    private var leftTriggerPressed = false
    private var rightTriggerPressed = false
    private var leftShoulderPressed = false
    private var rightShoulderPressed = false
    private var startPressed = false
    private var dpadUpPressed = false
    private var dpadDownPressed = false
    private var voicePressed = false
    private var selectPressed = false
    private let triggerThreshold: Float = 0.6
    private let debug: Bool
    private let diagnosticMode: Bool
    private let useYabai: Bool
    private let useCgs: Bool
    private let cgsDesktopsOnly: Bool
    private let pollGamepad: Bool
    private let yabaiPath: String?
    private let skyLight = SkyLight()
    private let diagnosticOrder: [String] = ["R2", "R1", "L2", "L1"]
    private var diagnosticIndex = 0
    private var pollTimer: Timer?
    private var hasPrintedControllerSummary = false

    init(debug: Bool, diagnosticMode: Bool, useYabai: Bool, useCgs: Bool, cgsDesktopsOnly: Bool, pollGamepad: Bool) {
        self.debug = debug
        self.diagnosticMode = diagnosticMode
        self.useYabai = useYabai
        self.useCgs = useCgs
        self.cgsDesktopsOnly = cgsDesktopsOnly
        self.pollGamepad = pollGamepad
        self.yabaiPath = ControllerMapper.resolveYabaiPath()
    }

    func start() {
        GCController.shouldMonitorBackgroundEvents = true
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(controllerDidConnect(_:)),
            name: .GCControllerDidConnect,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(controllerDidDisconnect(_:)),
            name: .GCControllerDidDisconnect,
            object: nil
        )

        GCController.startWirelessControllerDiscovery {}

        if GCController.controllers().isEmpty {
            print("Waiting for controller connection...")
        } else {
            GCController.controllers().forEach { registerController($0) }
        }

        if debug {
            printControllerSummary()
        }
        if pollGamepad {
            pollTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
                self?.pollGamepadInputs()
            }
        }
    }

    @objc private func controllerDidConnect(_ notification: Notification) {
        guard let controller = notification.object as? GCController else { return }
        print("Connected: \(controller.vendorName ?? "Controller")")
        registerController(controller)
    }

    @objc private func controllerDidDisconnect(_ notification: Notification) {
        guard let controller = notification.object as? GCController else { return }
        print("Disconnected: \(controller.vendorName ?? "Controller")")
    }

    private func configure(_ controller: GCController) {
        guard let gamepad = controller.extendedGamepad else {
            print("No extended gamepad profile available.")
            return
        }

        let profile = controller.physicalInputProfile
        elementNames = profile.elements.reduce(into: [:]) { result, entry in
            result[ObjectIdentifier(entry.value)] = entry.key
        }

        if debug {
            print("Extended gamepad available.")
            gamepad.valueChangedHandler = { _, element in
                let name = self.elementNames[ObjectIdentifier(element)] ?? element.debugName
                let value = element.debugValue
                print("Input: \(name) -> \(value)")
            }
        }

        gamepad.leftTrigger.valueChangedHandler = { [weak self] _, value, _ in
            self?.handleTrigger(value: value, isLeft: true)
        }

        gamepad.rightTrigger.valueChangedHandler = { [weak self] _, value, _ in
            self?.handleTrigger(value: value, isLeft: false)
        }

        gamepad.rightShoulder.valueChangedHandler = { [weak self] _, value, pressed in
            self?.handleRightShoulder(value: value, pressed: pressed)
        }

        gamepad.leftShoulder.valueChangedHandler = { [weak self] _, value, pressed in
            self?.handleLeftShoulder(value: value, pressed: pressed)
        }

        gamepad.buttonY.valueChangedHandler = { [weak self] _, value, pressed in
            self?.handleVoiceInput(value: value, pressed: pressed)
        }

        gamepad.buttonMenu.valueChangedHandler = { [weak self] _, _, _ in
            self?.handleStartButtonFromGamepad()
        }

        gamepad.buttonOptions?.valueChangedHandler = { [weak self] _, _, _ in
            self?.handleSelectButtonFromGamepad()
        }

        gamepad.dpad.up.valueChangedHandler = { [weak self] _, _, _ in
            self?.handleDpadFromGamepad()
        }

        gamepad.dpad.down.valueChangedHandler = { [weak self] _, _, _ in
            self?.handleDpadFromGamepad()
        }

        if !gamepads.contains(where: { $0 === gamepad }) {
            gamepads.append(gamepad)
        }

        print("Mapped: L2->Ctrl+Left, R2->Ctrl+Right, L1->Ctrl+Shift+Tab, R1->Ctrl+Tab, Y->Option+F1, Start->Return, Select->Window Cycle")
        if diagnosticMode {
            print("Diagnostic: press \(diagnosticOrder[diagnosticIndex])")
        }
    }

    private func registerController(_ controller: GCController) {
        if controllers.contains(where: { $0 === controller }) {
            return
        }
        controllers.append(controller)
        configure(controller)
        if debug {
            printControllerSummary()
        }
    }

    private func printControllerSummary() {
        guard !hasPrintedControllerSummary else { return }
        let names = controllers.map { $0.vendorName ?? "Controller" }
        print("Controllers: \(names.isEmpty ? "none" : names.joined(separator: ", "))")
        hasPrintedControllerSummary = true
    }

    private func pollGamepadInputs() {
        guard let gamepad = gamepads.first else { return }
        let leftValue = gamepad.leftTrigger.value
        let rightValue = gamepad.rightTrigger.value
        let l1Pressed = gamepad.leftShoulder.isPressed
        let r1Pressed = gamepad.rightShoulder.isPressed
        let startState = startButtonState(gamepad: gamepad)
        let selectState = selectButtonState(gamepad: gamepad)
        let dpadState = dpadState(gamepad: gamepad)
        let yPressed = gamepad.buttonY.isPressed
        let yValue = gamepad.buttonY.value

        if debug && (leftValue > 0 || rightValue > 0 || l1Pressed || r1Pressed || yPressed || startState.pressed || selectState.pressed || dpadState.upPressed || dpadState.downPressed) {
            print("Poll: L2=\(leftValue) R2=\(rightValue) L1=\(l1Pressed) R1=\(r1Pressed) Y=\(yPressed) Start=\(startState.pressed) Select=\(selectState.pressed) DpadUp=\(dpadState.upPressed) DpadDown=\(dpadState.downPressed)")
        }

        handleTrigger(value: leftValue, isLeft: true)
        handleTrigger(value: rightValue, isLeft: false)
        handleLeftShoulder(value: gamepad.leftShoulder.value, pressed: l1Pressed)
        handleRightShoulder(value: gamepad.rightShoulder.value, pressed: r1Pressed)
        handleVoiceInput(value: yValue, pressed: yPressed)
        handleStartButton(value: startState.value, pressed: startState.pressed)
        handleSelectButton(value: selectState.value, pressed: selectState.pressed)
        handleDpadUp(value: dpadState.upValue, pressed: dpadState.upPressed)
        handleDpadDown(value: dpadState.downValue, pressed: dpadState.downPressed)
    }

    private func handleTrigger(value: Float, isLeft: Bool) {
        if isLeft {
            if value > triggerThreshold && !leftTriggerPressed {
                leftTriggerPressed = true
                if debug {
                    print("Input: L2 pressed (value=\(value))")
                }
                if !switchSpace(direction: "prev") && !switchSpaceCgs(direction: "prev") {
                    sendCombo(keyCode: 123, modifiers: [59], label: "L2 -> Ctrl+Left", diagnosticKey: "L2")
                }
            } else if value < (triggerThreshold * 0.5) {
                if debug && leftTriggerPressed {
                    print("Input: L2 released (value=\(value))")
                }
                leftTriggerPressed = false
            }
        } else {
            if value > triggerThreshold && !rightTriggerPressed {
                rightTriggerPressed = true
                if debug {
                    print("Input: R2 pressed (value=\(value))")
                }
                if !switchSpace(direction: "next") && !switchSpaceCgs(direction: "next") {
                    sendCombo(keyCode: 124, modifiers: [59], label: "R2 -> Ctrl+Right", diagnosticKey: "R2")
                }
            } else if value < (triggerThreshold * 0.5) {
                if debug && rightTriggerPressed {
                    print("Input: R2 released (value=\(value))")
                }
                rightTriggerPressed = false
            }
        }
    }

    private func handleRightShoulder(value: Float, pressed: Bool) {
        if pressed || value > 0.5 {
            guard !rightShoulderPressed else { return }
            rightShoulderPressed = true
            if debug {
                print("Input: R1 pressed (value=\(value))")
            }
            sendCombo(keyCode: 48, modifiers: [59], label: "R1 -> Ctrl+Tab", diagnosticKey: "R1")
        } else {
            if debug && rightShoulderPressed {
                print("Input: R1 released (value=\(value))")
            }
            rightShoulderPressed = false
        }
    }

    private func handleLeftShoulder(value: Float, pressed: Bool) {
        if pressed || value > 0.5 {
            guard !leftShoulderPressed else { return }
            leftShoulderPressed = true
            if debug {
                print("Input: L1 pressed (value=\(value))")
            }
            sendCombo(keyCode: 48, modifiers: [59, 56], label: "L1 -> Ctrl+Shift+Tab", diagnosticKey: "L1")
        } else {
            if debug && leftShoulderPressed {
                print("Input: L1 released (value=\(value))")
            }
            leftShoulderPressed = false
        }
    }

    private func handleVoiceInput(value: Float, pressed: Bool) {
        if pressed || value > 0.5 {
            guard !voicePressed else { return }
            voicePressed = true
            sendCombo(keyCode: 122, modifiers: [58], label: "Y -> Option+F1", diagnosticKey: "Y")
        } else {
            voicePressed = false
        }
    }

    private func handleStartButton(value: Float, pressed: Bool) {
        if pressed || value > 0.5 {
            startPressed = true
            return
        }
        guard startPressed else { return }
        startPressed = false
        sendCombo(keyCode: 36, modifiers: [], label: "Start -> Return", diagnosticKey: "Start")
    }

    private func handleStartButtonFromGamepad() {
        guard let gamepad = gamepads.first else { return }
        let state = startButtonState(gamepad: gamepad)
        handleStartButton(value: state.value, pressed: state.pressed)
    }

    private func startButtonState(gamepad: GCExtendedGamepad) -> (pressed: Bool, value: Float) {
        let menuPressed = gamepad.buttonMenu.isPressed
        let menuValue = gamepad.buttonMenu.value
        let pressed = menuPressed
        let value = menuValue
        return (pressed, value)
    }

    private func handleSelectButton(value: Float, pressed: Bool) {
        if pressed || value > 0.5 {
            selectPressed = true
            return
        }
        guard selectPressed else { return }
        selectPressed = false
        if useCgs && skyLight.focusNextWindowInCurrentSpace(debug: debug) {
            if debug {
                print("CGS focus next window: ok")
            }
        } else {
            sendCombo(keyCode: 118, modifiers: [59], label: "Select -> Ctrl+F4", diagnosticKey: "Select")
        }
    }

    private func handleSelectButtonFromGamepad() {
        guard let gamepad = gamepads.first else { return }
        let state = selectButtonState(gamepad: gamepad)
        handleSelectButton(value: state.value, pressed: state.pressed)
    }

    private func selectButtonState(gamepad: GCExtendedGamepad) -> (pressed: Bool, value: Float) {
        let optionsPressed = gamepad.buttonOptions?.isPressed ?? false
        let optionsValue = gamepad.buttonOptions?.value ?? 0
        return (optionsPressed, optionsValue)
    }

    private func handleDpadUp(value: Float, pressed: Bool) {
        if pressed || value > 0.5 {
            dpadUpPressed = true
            return
        }
        guard dpadUpPressed else { return }
        dpadUpPressed = false
        sendCombo(keyCode: 126, modifiers: [], label: "Dpad Up -> Arrow Up", diagnosticKey: "DpadUp")
    }

    private func handleDpadDown(value: Float, pressed: Bool) {
        if pressed || value > 0.5 {
            dpadDownPressed = true
            return
        }
        guard dpadDownPressed else { return }
        dpadDownPressed = false
        sendCombo(keyCode: 125, modifiers: [], label: "Dpad Down -> Arrow Down", diagnosticKey: "DpadDown")
    }

    private func handleDpadFromGamepad() {
        guard let gamepad = gamepads.first else { return }
        let state = dpadState(gamepad: gamepad)
        handleDpadUp(value: state.upValue, pressed: state.upPressed)
        handleDpadDown(value: state.downValue, pressed: state.downPressed)
    }

    private func dpadState(gamepad: GCExtendedGamepad) -> (upPressed: Bool, upValue: Float, downPressed: Bool, downValue: Float) {
        let upPressed = gamepad.dpad.up.isPressed
        let upValue = gamepad.dpad.up.value
        let downPressed = gamepad.dpad.down.isPressed
        let downValue = gamepad.dpad.down.value
        let axisValue = gamepad.dpad.yAxis.value
        let axisUp = axisValue > 0.5
        let axisDown = axisValue < -0.5
        let finalUpPressed = upPressed || axisUp
        let finalDownPressed = downPressed || axisDown
        let finalUpValue = max(upValue, axisValue > 0 ? axisValue : 0)
        let finalDownValue = max(downValue, axisValue < 0 ? -axisValue : 0)
        return (finalUpPressed, finalUpValue, finalDownPressed, finalDownValue)
    }

    private func sendCombo(keyCode: CGKeyCode, modifiers: [CGKeyCode], label: String, diagnosticKey: String) {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        if debug {
            print("Send: \(label)")
        }
        let flags = flagsFor(modifiers: modifiers)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
        keyDown?.flags = flags
        keyDown?.post(tap: .cghidEventTap)

        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        keyUp?.flags = flags
        keyUp?.post(tap: .cghidEventTap)

        if diagnosticMode {
            advanceDiagnostic(expected: diagnosticKey)
        }
    }

    private func switchSpace(direction: String) -> Bool {
        guard useYabai else { return false }
        guard let path = yabaiPath else {
            if debug {
                print("Yabai not found; fallback to key combo.")
            }
            return false
        }
        let result = runProcess(path: path, arguments: ["-m", "space", "--focus", direction])
        if debug {
            print("Yabai switch \(direction): \(result ? "ok" : "failed")")
        }
        return result
    }

    private func switchSpaceCgs(direction: String) -> Bool {
        guard useCgs else { return false }
        let result = skyLight.switchSpace(direction: direction, desktopsOnly: cgsDesktopsOnly, debug: debug)
        if debug {
            print("CGS switch \(direction): \(result ? "ok" : "failed")")
        }
        return result
    }

    private func runProcess(path: String, arguments: [String]) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            if debug {
                print("Process error: \(error)")
            }
            return false
        }
    }

    private static func resolveYabaiPath() -> String? {
        let candidates = ["/opt/homebrew/bin/yabai", "/usr/local/bin/yabai"]
        for candidate in candidates where FileManager.default.isExecutableFile(atPath: candidate) {
            return candidate
        }
        return nil
    }

    private func flagsFor(modifiers: [CGKeyCode]) -> CGEventFlags {
        var flags = CGEventFlags()
        for modifier in modifiers {
            switch modifier {
            case 55, 54:
                flags.insert(.maskCommand)
            case 56, 60:
                flags.insert(.maskShift)
            case 59, 62:
                flags.insert(.maskControl)
            case 58, 61:
                flags.insert(.maskAlternate)
            default:
                break
            }
        }
        return flags
    }

    private func advanceDiagnostic(expected: String) {
        guard diagnosticIndex < diagnosticOrder.count else { return }
        if diagnosticOrder[diagnosticIndex] == expected {
            diagnosticIndex += 1
            if diagnosticIndex < diagnosticOrder.count {
                print("Diagnostic: press \(diagnosticOrder[diagnosticIndex])")
            } else {
                print("Diagnostic: complete")
            }
        } else {
            print("Diagnostic: got \(expected), expected \(diagnosticOrder[diagnosticIndex])")
        }
    }
}

let arguments = CommandLine.arguments
let debug = arguments.contains("--debug")
let diagnosticMode = arguments.contains("--diagnostic")
let useYabai = arguments.contains("--use-yabai")
let useCgs = arguments.contains("--use-cgs")
let cgsDesktopsOnly = arguments.contains("--cgs-desktops-only")
let pollGamepad = arguments.contains("--poll-gamepad")

let mapper = ControllerMapper(
    debug: debug,
    diagnosticMode: diagnosticMode,
    useYabai: useYabai,
    useCgs: useCgs,
    cgsDesktopsOnly: cgsDesktopsOnly,
    pollGamepad: pollGamepad
)
mapper.start()
DispatchQueue.main.async {
    // Keep the run loop alive for controller events.
}
RunLoop.main.run()

private extension GCControllerElement {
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
