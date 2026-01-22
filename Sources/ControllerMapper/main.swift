import Foundation
import GameController
import ApplicationServices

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
    private var xPressed = false
    private let scrollDeadzone: Float = 0.2
    private let scrollMaxStep: Int32 = 30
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

        gamepad.buttonX.valueChangedHandler = { [weak self] _, value, pressed in
            self?.handleAltTab(value: value, pressed: pressed)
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

        print("Mapped: L2->Ctrl+Left, R2->Ctrl+Right, L1->Ctrl+Shift+Tab, R1->Ctrl+Tab, X->Cmd+Tab, Y->Option+F1, Start->Return, Select->Window Cycle, RightStickY->Scroll")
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
        let xPressed = gamepad.buttonX.isPressed
        let xValue = gamepad.buttonX.value
        let rightStickY = gamepad.rightThumbstick.yAxis.value

        if debug && (leftValue > 0 || rightValue > 0 || l1Pressed || r1Pressed || xPressed || yPressed || startState.pressed || selectState.pressed || dpadState.upPressed || dpadState.downPressed || abs(rightStickY) > scrollDeadzone) {
            print("Poll: L2=\(leftValue) R2=\(rightValue) L1=\(l1Pressed) R1=\(r1Pressed) X=\(xPressed) Y=\(yPressed) Start=\(startState.pressed) Select=\(selectState.pressed) DpadUp=\(dpadState.upPressed) DpadDown=\(dpadState.downPressed) RightY=\(rightStickY)")
        }

        handleTrigger(value: leftValue, isLeft: true)
        handleTrigger(value: rightValue, isLeft: false)
        handleLeftShoulder(value: gamepad.leftShoulder.value, pressed: l1Pressed)
        handleRightShoulder(value: gamepad.rightShoulder.value, pressed: r1Pressed)
        handleAltTab(value: xValue, pressed: xPressed)
        handleVoiceInput(value: yValue, pressed: yPressed)
        handleStartButton(value: startState.value, pressed: startState.pressed)
        handleSelectButton(value: selectState.value, pressed: selectState.pressed)
        handleDpadUp(value: dpadState.upValue, pressed: dpadState.upPressed)
        handleDpadDown(value: dpadState.downValue, pressed: dpadState.downPressed)
        handleRightStickScroll(value: rightStickY)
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

    private func handleAltTab(value: Float, pressed: Bool) {
        if pressed || value > 0.5 {
            xPressed = true
            return
        }
        guard xPressed else { return }
        xPressed = false
        sendCombo(keyCode: 48, modifiers: [55], label: "X -> Cmd+Tab", diagnosticKey: "X")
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

    private func handleRightStickScroll(value: Float) {
        if abs(value) < scrollDeadzone { return }
        let scaled = Int32(value * Float(scrollMaxStep))
        if scaled != 0 {
            sendScroll(deltaY: scaled)
        }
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

    private func sendScroll(deltaY: Int32) {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        let event = CGEvent(scrollWheelEvent2Source: source, units: .pixel, wheelCount: 1, wheel1: deltaY, wheel2: 0, wheel3: 0)
        event?.post(tap: .cghidEventTap)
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
