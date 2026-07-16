import Foundation
import GameController
import ApplicationServices
import AppKit

private enum PointerSensitivity: String, CaseIterable {
    case low
    case normal
    case fast
    case turbo

    static let defaultsKey = "mashdeck.pointerSensitivity"

    static func current(defaults: UserDefaults = .standard) -> PointerSensitivity {
        guard let rawValue = defaults.string(forKey: defaultsKey), let sensitivity = PointerSensitivity(rawValue: rawValue) else {
            return .fast
        }
        return sensitivity
    }

    var displayName: String {
        rawValue.capitalized
    }

    var maxStep: CGFloat {
        switch self {
        case .low: return 28
        case .normal: return 42
        case .fast: return 58
        case .turbo: return 78
        }
    }

    var next: PointerSensitivity {
        let values = Self.allCases
        guard let index = values.firstIndex(of: self) else { return .fast }
        return values[(index + 1) % values.count]
    }
}

final class ControllerMapper {
    private var controllers: [GCController] = []
    private var gamepads: [GCExtendedGamepad] = []
    var onControllersChanged: (([GCController]) -> Void)?
    var onEnabledChanged: ((Bool) -> Void)?
    private let elementNames = ElementNameResolver()
    private var leftTriggerPressed = false
    private var rightTriggerPressed = false
    private var leftShoulderPressed = false
    private var rightShoulderPressed = false
    private var aPressed = false
    private var bPressed = false
    private var l3Pressed = false
    private var r3Pressed = false
    private var startPressed = false
    private var dpadUpPressed = false
    private var dpadDownPressed = false
    private var dpadLeftPressed = false
    private var dpadRightPressed = false
    private var voicePressed = false
    private var selectPressed = false
    private var xPressed = false
    private let scrollDeadzone: Float = 0.2
    private let scrollMaxStep: Int32 = 30
    private let pointerDeadzone: Float = 0.15
    private var pointerSensitivity = PointerSensitivity.current()
    private let triggerPressThreshold: Float = 0.75
    private let triggerReleaseThreshold: Float = 0.45
    private var leftTriggerMouseButton: CGMouseButton?
    private var rightTriggerMouseButton: CGMouseButton?
    private var primaryMouseButtonDown = false
    private var secondaryMouseButtonDown = false
    private let config: ControllerConfig
    private let mappingStore: MappingStore
    private let yabaiPath: String?
    private let skyLight = SkyLight()
    private let radialMenuController: RadialMenuController
    private let hotCommandController: HotCommandController
    private let notificationBrowserController: NotificationBrowserController
    private lazy var hidConfigurationLoadResult = HIDDeviceConfigurationLoader.load()
    private lazy var hidMappers = hidConfigurationLoadResult.configurations.map { configuration in
        HIDDeviceMapper(configuration: configuration, debug: config.debug) { [weak self] input, pressed, value in
            self?.handleHIDInput(input, pressed: pressed, value: value)
        }
    }
    private let diagnosticOrder: [String] = ["R2", "R1", "L2", "L1"]
    private var diagnosticIndex = 0
    private var pollTimer: Timer?
    private var hasPrintedControllerSummary = false
    private var isEnabled = true
    private var lastIgnoredInput: ControlInput?
    private var lastIgnoredLogTime: Date?

    var hidStatusSummary: String {
        let deviceSummary = hidMappers.isEmpty
            ? "none configured"
            : hidMappers.map(\.statusSummary).joined(separator: "; ")
        let errorSummary = hidConfigurationLoadResult.errors.isEmpty
            ? ""
            : "; \(hidConfigurationLoadResult.errors.count) configuration error(s)"
        return "\(deviceSummary)\(errorSummary); directory \(hidConfigurationLoadResult.directoryURL.path)"
    }

    init(config: ControllerConfig, mappingStore: MappingStore) {
        self.config = config
        self.mappingStore = mappingStore
        self.yabaiPath = ControllerMapper.resolveYabaiPath()
        let radialStore = RadialMenuStore()
        self.radialMenuController = RadialMenuController(store: radialStore)
        let hotStore = HotCommandStore()
        self.hotCommandController = HotCommandController(store: hotStore)
        let notificationStore = NotificationStore()
        self.notificationBrowserController = NotificationBrowserController(store: notificationStore)
        self.radialMenuController.onActionSelected = { [weak self] action, direction in
            self?.performRadialAction(action, direction: direction)
        }
        self.hotCommandController.onActionSelected = { [weak self] item, index in
            self?.performHotCommandAction(item, index: index)
        }
    }

    func start() {
        for error in hidConfigurationLoadResult.errors {
            AppLog.shared.log("HID configuration error: \(error)", level: .warning)
        }
        if hidMappers.isEmpty {
            AppLog.shared.log(
                "No HID device configurations found in \(hidConfigurationLoadResult.directoryURL.path)",
                level: .info
            )
        }
        hidMappers.forEach { $0.start() }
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
            AppLog.shared.log("Waiting for controller connection...", level: .info)
        } else {
            GCController.controllers().forEach { registerController($0) }
        }

        if config.debug {
            printControllerSummary()
        }
        if config.pollGamepad {
            pollTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
                self?.pollGamepadInputs()
            }
        }
    }

    @objc private func controllerDidConnect(_ notification: Notification) {
        guard let controller = notification.object as? GCController else { return }
        AppLog.shared.log("Connected: \(controller.vendorName ?? "Controller")", level: .info)
        registerController(controller)
    }

    @objc private func controllerDidDisconnect(_ notification: Notification) {
        guard let controller = notification.object as? GCController else { return }
        AppLog.shared.log("Disconnected: \(controller.vendorName ?? "Controller")", level: .info)
        unregisterController(controller)
    }

    private func configure(_ controller: GCController) {
        guard let gamepad = controller.extendedGamepad else {
            AppLog.shared.log("No extended gamepad profile available.", level: .warning)
            return
        }

        let profile = controller.physicalInputProfile
        elementNames.update(from: profile)

        if config.debug {
            AppLog.shared.log("Extended gamepad available.", level: .debug)
            gamepad.valueChangedHandler = { _, element in
                let name = self.elementNames.name(for: element)
                let value = element.debugValue
                AppLog.shared.log("Input: \(name) -> \(value)", level: .debug)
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

        if let leftThumbstickButton = gamepad.leftThumbstickButton {
            leftThumbstickButton.valueChangedHandler = { [weak self] _, value, pressed in
                self?.handleLeftStickButton(value: value, pressed: pressed)
            }
        }

        if let rightThumbstickButton = gamepad.rightThumbstickButton {
            rightThumbstickButton.valueChangedHandler = { [weak self] _, value, pressed in
                self?.handleRightStickButton(value: value, pressed: pressed)
            }
        }

        gamepad.leftThumbstick.valueChangedHandler = { [weak self] _, x, y in
            guard let self, !self.config.pollGamepad || self.isControllerOverlayVisible else { return }
            self.handleLeftStickInput(x: x, y: y)
        }

        gamepad.rightThumbstick.valueChangedHandler = { [weak self] _, x, y in
            guard let self, !self.config.pollGamepad || self.isControllerOverlayVisible else { return }
            self.handleRightStickInput(x: x, y: y)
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

        gamepad.dpad.left.valueChangedHandler = { [weak self] _, _, _ in
            self?.handleDpadFromGamepad()
        }

        gamepad.dpad.right.valueChangedHandler = { [weak self] _, _, _ in
            self?.handleDpadFromGamepad()
        }

        if !gamepads.contains(where: { $0 === gamepad }) {
            gamepads.append(gamepad)
        }

        let mappingSummary = mappingStore.mappingSummary()
            .map { "\($0.label)->\($0.detail)" }
            .joined(separator: ", ")
        AppLog.shared.log("Mapped: \(mappingSummary)", level: .info)
        if config.debug {
            AppLog.shared.log("Mappings:", level: .debug)
            for descriptor in ControllerMappings.descriptors(using: mappingStore) {
                AppLog.shared.log("  \(descriptor.label): \(descriptor.detail)", level: .debug)
            }
        }
        if config.diagnosticMode {
            AppLog.shared.log("Diagnostic: press \(diagnosticOrder[diagnosticIndex])", level: .info)
        }
    }

    private func handleHIDInput(_ input: ControlInput, pressed: Bool, value: Float) {
        switch input {
        case .a:
            handleButtonA(value: value, pressed: pressed)
        case .b:
            handleButtonB(value: value, pressed: pressed)
        case .l2:
            handleTrigger(value: value, isLeft: true)
        case .r2:
            handleTrigger(value: value, isLeft: false)
        case .l1:
            handleLeftShoulder(value: value, pressed: pressed)
        case .r1:
            handleRightShoulder(value: value, pressed: pressed)
        case .l3:
            handleLeftStickButton(value: value, pressed: pressed)
        case .r3:
            handleRightStickButton(value: value, pressed: pressed)
        case .x:
            handleAltTab(value: value, pressed: pressed)
        case .y:
            handleVoiceInput(value: value, pressed: pressed)
        case .start:
            handleStartButton(value: value, pressed: pressed)
        case .select:
            handleSelectButton(value: value, pressed: pressed)
        case .dpadUp:
            handleDpadUp(value: value, pressed: pressed)
        case .dpadDown:
            handleDpadDown(value: value, pressed: pressed)
        case .dpadLeft:
            handleDpadLeft(value: value, pressed: pressed)
        case .dpadRight:
            handleDpadRight(value: value, pressed: pressed)
        case .leftStickY:
            handleLeftStickInput(x: 0, y: value)
        case .rightStickY:
            handleRightStickScroll(value: value)
        }
    }

    private func registerController(_ controller: GCController) {
        if controllers.contains(where: { $0 === controller }) {
            return
        }
        controllers.append(controller)
        configure(controller)
        if config.debug {
            printControllerSummary()
        }
        onControllersChanged?(controllers)
    }

    private func unregisterController(_ controller: GCController) {
        controllers.removeAll { $0 === controller }
        if let gamepad = controller.extendedGamepad {
            gamepads.removeAll { $0 === gamepad }
        }
        onControllersChanged?(controllers)
    }

    private func printControllerSummary() {
        guard !hasPrintedControllerSummary else { return }
        let names = controllers.map { $0.vendorName ?? "Controller" }
        AppLog.shared.log("Controllers: \(names.isEmpty ? "none" : names.joined(separator: ", "))", level: .info)
        hasPrintedControllerSummary = true
    }

    private func pollGamepadInputs() {
        guard let gamepad = gamepads.first else { return }
        let leftValue = gamepad.leftTrigger.value
        let rightValue = gamepad.rightTrigger.value
        let l1Pressed = gamepad.leftShoulder.isPressed
        let r1Pressed = gamepad.rightShoulder.isPressed
        let l3Pressed = gamepad.leftThumbstickButton?.isPressed ?? false
        let l3Value = gamepad.leftThumbstickButton?.value ?? 0
        let r3Pressed = gamepad.rightThumbstickButton?.isPressed ?? false
        let r3Value = gamepad.rightThumbstickButton?.value ?? 0
        let startState = startButtonState(gamepad: gamepad)
        let selectState = selectButtonState(gamepad: gamepad)
        let dpadState = dpadState(gamepad: gamepad)
        let aPressed = gamepad.buttonA.isPressed
        let aValue = gamepad.buttonA.value
        let bPressed = gamepad.buttonB.isPressed
        let bValue = gamepad.buttonB.value
        let yPressed = gamepad.buttonY.isPressed
        let yValue = gamepad.buttonY.value
        let xPressed = gamepad.buttonX.isPressed
        let xValue = gamepad.buttonX.value
        let rightStickX = gamepad.rightThumbstick.xAxis.value
        let rightStickY = gamepad.rightThumbstick.yAxis.value
        let leftStickX = gamepad.leftThumbstick.xAxis.value
        let leftStickY = gamepad.leftThumbstick.yAxis.value

        if config.debug && (leftValue > 0 || rightValue > 0 || l1Pressed || r1Pressed || l3Pressed || r3Pressed || aPressed || bPressed || xPressed || yPressed || startState.pressed || selectState.pressed || dpadState.upPressed || dpadState.downPressed || dpadState.leftPressed || dpadState.rightPressed || abs(rightStickX) > scrollDeadzone || abs(rightStickY) > scrollDeadzone || abs(leftStickX) > scrollDeadzone || abs(leftStickY) > scrollDeadzone) {
            AppLog.shared.log("Poll: L2=\(leftValue) R2=\(rightValue) L1=\(l1Pressed) R1=\(r1Pressed) L3=\(l3Pressed) R3=\(r3Pressed) A=\(aPressed) B=\(bPressed) X=\(xPressed) Y=\(yPressed) Start=\(startState.pressed) Select=\(selectState.pressed) DpadUp=\(dpadState.upPressed) DpadDown=\(dpadState.downPressed) DpadLeft=\(dpadState.leftPressed) DpadRight=\(dpadState.rightPressed) Left=(\(leftStickX),\(leftStickY)) Right=(\(rightStickX),\(rightStickY))", level: .debug)
        }

        handleTrigger(value: leftValue, isLeft: true)
        handleTrigger(value: rightValue, isLeft: false)
        handleLeftShoulder(value: gamepad.leftShoulder.value, pressed: l1Pressed)
        handleRightShoulder(value: gamepad.rightShoulder.value, pressed: r1Pressed)
        handleLeftStickButton(value: l3Value, pressed: l3Pressed)
        handleRightStickButton(value: r3Value, pressed: r3Pressed)
        handleButtonA(value: aValue, pressed: aPressed)
        handleButtonB(value: bValue, pressed: bPressed)
        handleAltTab(value: xValue, pressed: xPressed)
        handleVoiceInput(value: yValue, pressed: yPressed)
        handleStartButton(value: startState.value, pressed: startState.pressed)
        handleSelectButton(value: selectState.value, pressed: selectState.pressed)
        handleDpadUp(value: dpadState.upValue, pressed: dpadState.upPressed)
        handleDpadDown(value: dpadState.downValue, pressed: dpadState.downPressed)
        handleDpadLeft(value: dpadState.leftValue, pressed: dpadState.leftPressed)
        handleDpadRight(value: dpadState.rightValue, pressed: dpadState.rightPressed)
        handleRightStickInput(x: rightStickX, y: rightStickY)
        handleLeftStickInput(x: leftStickX, y: leftStickY)
    }

    private func handleTrigger(value: Float, isLeft: Bool) {
        let input: ControlInput = isLeft ? .l2 : .r2
        guard shouldHandleInput(input) else { return }
        if isLeft {
            if value > triggerPressThreshold && !leftTriggerPressed {
                leftTriggerPressed = true
                if config.debug {
                    AppLog.shared.log("Input: L2 pressed (value=\(value))", level: .debug)
                }
                let action = mappingStore.action(for: .l2)
                if let button = mouseButton(for: action) {
                    leftTriggerMouseButton = button
                    sendMouseButton(button, isDown: true)
                } else {
                    performAction(action, input: .l2, value: value)
                }
            } else if value < triggerReleaseThreshold {
                if config.debug && leftTriggerPressed {
                    AppLog.shared.log("Input: L2 released (value=\(value))", level: .debug)
                }
                if let button = leftTriggerMouseButton {
                    sendMouseButton(button, isDown: false)
                    leftTriggerMouseButton = nil
                }
                leftTriggerPressed = false
            }
        } else {
            if value > triggerPressThreshold && !rightTriggerPressed {
                rightTriggerPressed = true
                if config.debug {
                    AppLog.shared.log("Input: R2 pressed (value=\(value))", level: .debug)
                }
                let action = mappingStore.action(for: .r2)
                if let button = mouseButton(for: action) {
                    rightTriggerMouseButton = button
                    sendMouseButton(button, isDown: true)
                } else {
                    performAction(action, input: .r2, value: value)
                }
            } else if value < triggerReleaseThreshold {
                if config.debug && rightTriggerPressed {
                    AppLog.shared.log("Input: R2 released (value=\(value))", level: .debug)
                }
                if let button = rightTriggerMouseButton {
                    sendMouseButton(button, isDown: false)
                    rightTriggerMouseButton = nil
                }
                rightTriggerPressed = false
            }
        }
    }

    private func handleRightShoulder(value: Float, pressed: Bool) {
        guard shouldHandleInput(.r1) else { return }
        if pressed || value > 0.5 {
            guard !rightShoulderPressed else { return }
            rightShoulderPressed = true
            if config.debug {
                AppLog.shared.log("Input: R1 pressed (value=\(value))", level: .debug)
            }
            performAction(mappingStore.action(for: .r1), input: .r1, value: value)
        } else {
            if config.debug && rightShoulderPressed {
                AppLog.shared.log("Input: R1 released (value=\(value))", level: .debug)
            }
            rightShoulderPressed = false
        }
    }

    private func handleLeftShoulder(value: Float, pressed: Bool) {
        guard shouldHandleInput(.l1) else { return }
        if pressed || value > 0.5 {
            guard !leftShoulderPressed else { return }
            leftShoulderPressed = true
            if config.debug {
                AppLog.shared.log("Input: L1 pressed (value=\(value))", level: .debug)
            }
            performAction(mappingStore.action(for: .l1), input: .l1, value: value)
        } else {
            if config.debug && leftShoulderPressed {
                AppLog.shared.log("Input: L1 released (value=\(value))", level: .debug)
            }
            leftShoulderPressed = false
        }
    }

    private func handleVoiceInput(value: Float, pressed: Bool) {
        guard shouldHandleInput(.y) else { return }
        if pressed || value > 0.5 {
            guard !voicePressed else { return }
            voicePressed = true
            performAction(mappingStore.action(for: .y), input: .y, value: value)
        } else {
            voicePressed = false
        }
    }

    private func handleAltTab(value: Float, pressed: Bool) {
        guard shouldHandleInput(.x) else { return }
        if pressed || value > 0.5 {
            xPressed = true
            return
        }
        guard xPressed else { return }
        xPressed = false
        performAction(mappingStore.action(for: .x), input: .x, value: value)
    }

    private func handleLeftStickButton(value: Float, pressed: Bool) {
        guard shouldHandleInput(.l3) else { return }
        if pressed || value > 0.5 {
            l3Pressed = true
            return
        }
        guard l3Pressed else { return }
        l3Pressed = false
        performAction(mappingStore.action(for: .l3), input: .l3, value: value)
    }

    private func handleRightStickButton(value: Float, pressed: Bool) {
        guard shouldHandleInput(.r3) else { return }
        if pressed || value > 0.5 {
            r3Pressed = true
            return
        }
        guard r3Pressed else { return }
        r3Pressed = false
        performAction(mappingStore.action(for: .r3), input: .r3, value: value)
    }

    private func handleButtonA(value: Float, pressed: Bool) {
        if notificationBrowserController.isVisible {
            if pressed || value > 0.5 {
                aPressed = true
                return
            }
            guard aPressed else { return }
            aPressed = false
            notificationBrowserController.confirmSelection()
            return
        }
        if hotCommandController.isVisible {
            if pressed || value > 0.5 {
                aPressed = true
                return
            }
            guard aPressed else { return }
            aPressed = false
            hotCommandController.confirmSelection()
            return
        }
        if radialMenuController.isVisible {
            if pressed || value > 0.5 {
                aPressed = true
                return
            }
            guard aPressed else { return }
            aPressed = false
            radialMenuController.confirmSelection()
            return
        }
        guard shouldHandleInput(.a) else { return }
        if pressed || value > 0.5 {
            aPressed = true
            return
        }
        guard aPressed else { return }
        aPressed = false
        performAction(mappingStore.action(for: .a), input: .a, value: value)
    }

    private func handleButtonB(value: Float, pressed: Bool) {
        if notificationBrowserController.isVisible {
            if pressed || value > 0.5 {
                bPressed = true
                return
            }
            guard bPressed else { return }
            bPressed = false
            notificationBrowserController.cancel()
            return
        }
        if hotCommandController.isVisible {
            if pressed || value > 0.5 {
                bPressed = true
                return
            }
            guard bPressed else { return }
            bPressed = false
            hotCommandController.cancel()
            return
        }
        if radialMenuController.isVisible {
            if pressed || value > 0.5 {
                bPressed = true
                return
            }
            guard bPressed else { return }
            bPressed = false
            radialMenuController.cancel()
            return
        }
        guard shouldHandleInput(.b) else { return }
        if pressed || value > 0.5 {
            bPressed = true
            return
        }
        guard bPressed else { return }
        bPressed = false
        performAction(mappingStore.action(for: .b), input: .b, value: value)
    }

    private func handleStartButton(value: Float, pressed: Bool) {
        guard shouldHandleInput(.start) else { return }
        if pressed || value > 0.5 {
            startPressed = true
            return
        }
        guard startPressed else { return }
        startPressed = false
        performAction(mappingStore.action(for: .start), input: .start, value: value)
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
        guard shouldHandleInput(.select) else { return }
        if pressed || value > 0.5 {
            selectPressed = true
            return
        }
        guard selectPressed else { return }
        selectPressed = false
        performAction(mappingStore.action(for: .select), input: .select, value: value)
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
        if notificationBrowserController.isVisible {
            if pressed || value > 0.5 {
                dpadUpPressed = true
                return
            }
            guard dpadUpPressed else { return }
            dpadUpPressed = false
            notificationBrowserController.moveSelection(delta: -1)
            return
        }
        if hotCommandController.isVisible {
            if pressed || value > 0.5 {
                dpadUpPressed = true
                return
            }
            guard dpadUpPressed else { return }
            dpadUpPressed = false
            hotCommandController.moveSelection(delta: -1)
            return
        }
        guard shouldHandleInput(.dpadUp) else { return }
        if pressed || value > 0.5 {
            dpadUpPressed = true
            return
        }
        guard dpadUpPressed else { return }
        dpadUpPressed = false
        performAction(mappingStore.action(for: .dpadUp), input: .dpadUp, value: value)
    }

    private func handleDpadDown(value: Float, pressed: Bool) {
        if notificationBrowserController.isVisible {
            if pressed || value > 0.5 {
                dpadDownPressed = true
                return
            }
            guard dpadDownPressed else { return }
            dpadDownPressed = false
            notificationBrowserController.moveSelection(delta: 1)
            return
        }
        if hotCommandController.isVisible {
            if pressed || value > 0.5 {
                dpadDownPressed = true
                return
            }
            guard dpadDownPressed else { return }
            dpadDownPressed = false
            hotCommandController.moveSelection(delta: 1)
            return
        }
        guard shouldHandleInput(.dpadDown) else { return }
        if pressed || value > 0.5 {
            dpadDownPressed = true
            return
        }
        guard dpadDownPressed else { return }
        dpadDownPressed = false
        performAction(mappingStore.action(for: .dpadDown), input: .dpadDown, value: value)
    }

    private func handleDpadLeft(value: Float, pressed: Bool) {
        guard shouldHandleInput(.dpadLeft) else { return }
        if pressed || value > 0.5 {
            dpadLeftPressed = true
            return
        }
        guard dpadLeftPressed else { return }
        dpadLeftPressed = false
        performAction(mappingStore.action(for: .dpadLeft), input: .dpadLeft, value: value)
    }

    private func handleDpadRight(value: Float, pressed: Bool) {
        guard shouldHandleInput(.dpadRight) else { return }
        if pressed || value > 0.5 {
            dpadRightPressed = true
            return
        }
        guard dpadRightPressed else { return }
        dpadRightPressed = false
        performAction(mappingStore.action(for: .dpadRight), input: .dpadRight, value: value)
    }

    private func handleRightStickScroll(value: Float) {
        handleRightStickInput(x: 0, y: value)
    }

    private func handleRightStickInput(x: Float, y: Float) {
        if notificationBrowserController.isVisible {
            notificationBrowserController.updateAxis(y: CGFloat(y))
            return
        }
        if hotCommandController.isVisible {
            hotCommandController.updateAxis(y: CGFloat(y))
            return
        }
        handleStick(input: .rightStickY, x: x, y: y)
    }

    private func handleLeftStickInput(x: Float, y: Float) {
        if notificationBrowserController.isVisible {
            notificationBrowserController.updateAxis(y: CGFloat(y))
            return
        }
        if hotCommandController.isVisible {
            hotCommandController.updateAxis(y: CGFloat(y))
            return
        }
        if radialMenuController.isVisible {
            radialMenuController.updateDirection(x: CGFloat(x), y: CGFloat(y))
            return
        }
        handleStick(input: .leftStickY, x: x, y: y)
    }

    private var isControllerOverlayVisible: Bool {
        notificationBrowserController.isVisible || hotCommandController.isVisible || radialMenuController.isVisible
    }

    private func handleStick(input: ControlInput, x: Float, y: Float) {
        guard shouldHandleInput(input) else { return }
        let action = mappingStore.action(for: input)
        if action == .mouseMove {
            sendMouseMove(x: x, y: y)
            return
        }
        handleStickScroll(input: input, value: y)
    }

    private func handleStickScroll(input: ControlInput, value: Float) {
        guard shouldHandleInput(input) else { return }
        guard mappingStore.action(for: input) == .scrollY else { return }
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
        handleDpadLeft(value: state.leftValue, pressed: state.leftPressed)
        handleDpadRight(value: state.rightValue, pressed: state.rightPressed)
    }

    private func dpadState(gamepad: GCExtendedGamepad) -> (upPressed: Bool, upValue: Float, downPressed: Bool, downValue: Float, leftPressed: Bool, leftValue: Float, rightPressed: Bool, rightValue: Float) {
        let upPressed = gamepad.dpad.up.isPressed
        let upValue = gamepad.dpad.up.value
        let downPressed = gamepad.dpad.down.isPressed
        let downValue = gamepad.dpad.down.value
        let leftPressed = gamepad.dpad.left.isPressed
        let leftValue = gamepad.dpad.left.value
        let rightPressed = gamepad.dpad.right.isPressed
        let rightValue = gamepad.dpad.right.value
        let axisValue = gamepad.dpad.yAxis.value
        let axisUp = axisValue > 0.5
        let axisDown = axisValue < -0.5
        let axisXValue = gamepad.dpad.xAxis.value
        let axisLeft = axisXValue < -0.5
        let axisRight = axisXValue > 0.5
        let finalUpPressed = upPressed || axisUp
        let finalDownPressed = downPressed || axisDown
        let finalUpValue = max(upValue, axisValue > 0 ? axisValue : 0)
        let finalDownValue = max(downValue, axisValue < 0 ? -axisValue : 0)
        let finalLeftPressed = leftPressed || axisLeft
        let finalRightPressed = rightPressed || axisRight
        let finalLeftValue = max(leftValue, axisXValue < 0 ? -axisXValue : 0)
        let finalRightValue = max(rightValue, axisXValue > 0 ? axisXValue : 0)
        return (finalUpPressed, finalUpValue, finalDownPressed, finalDownValue, finalLeftPressed, finalLeftValue, finalRightPressed, finalRightValue)
    }

    private func sendCombo(keyCode: CGKeyCode, modifiers: [CGKeyCode], label: String, diagnosticKey: String) {
        guard isEnabled else { return }
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        if config.debug {
            AppLog.shared.log("Send: \(label)", level: .debug)
        }
        let flags = flagsFor(modifiers: modifiers)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
        keyDown?.flags = flags
        keyDown?.post(tap: .cghidEventTap)

        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        keyUp?.flags = flags
        keyUp?.post(tap: .cghidEventTap)

        if config.diagnosticMode {
            advanceDiagnostic(expected: diagnosticKey)
        }
    }

    private func sendCombo(_ combo: KeyCombo, label: String, diagnosticKey: String) {
        guard let keyCode = KeyCodeResolver.keyCode(for: combo.key) else {
            AppLog.shared.log("Unrecognized key token: \(combo.key)", level: .warning)
            return
        }
        let modifierCodes = KeyCodeResolver.modifierKeyCodes(for: combo.modifiers)
        sendCombo(keyCode: keyCode, modifiers: modifierCodes, label: label, diagnosticKey: diagnosticKey)
    }

    private func sendText(_ text: String, label: String, diagnosticKey: String) {
        guard isEnabled else { return }
        let trimmed = text.trimmingCharacters(in: .newlines)
        guard !trimmed.isEmpty else { return }
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        let utf16 = Array(trimmed.utf16)
        guard !utf16.isEmpty else { return }

        if config.debug {
            AppLog.shared.log("Insert text: \(label)", level: .debug)
        }

        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false)
        utf16.withUnsafeBufferPointer { buffer in
            guard let base = buffer.baseAddress else { return }
            keyDown?.keyboardSetUnicodeString(stringLength: buffer.count, unicodeString: base)
            keyUp?.keyboardSetUnicodeString(stringLength: buffer.count, unicodeString: base)
        }
        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)

        if config.diagnosticMode {
            advanceDiagnostic(expected: diagnosticKey)
        }
    }

    private func sendScroll(deltaY: Int32) {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        let event = CGEvent(scrollWheelEvent2Source: source, units: .pixel, wheelCount: 1, wheel1: deltaY, wheel2: 0, wheel3: 0)
        event?.post(tap: .cghidEventTap)
    }

    private func mouseButton(for action: MappingAction) -> CGMouseButton? {
        switch action {
        case .primaryClick:
            return .left
        case .secondaryClick:
            return .right
        default:
            return nil
        }
    }

    private func sendMouseButton(_ button: CGMouseButton, isDown: Bool) {
        guard let source = CGEventSource(stateID: .hidSystemState),
              let location = CGEvent(source: nil)?.location else { return }
        let type: CGEventType
        switch (button, isDown) {
        case (.left, true): type = .leftMouseDown
        case (.left, false): type = .leftMouseUp
        case (.right, true): type = .rightMouseDown
        case (.right, false): type = .rightMouseUp
        default: return
        }
        CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: location, mouseButton: button)?.post(tap: .cghidEventTap)
        if button == .left {
            primaryMouseButtonDown = isDown
        } else if button == .right {
            secondaryMouseButtonDown = isDown
        }
    }

    private func sendMouseClick(_ button: CGMouseButton) {
        sendMouseButton(button, isDown: true)
        sendMouseButton(button, isDown: false)
    }

    private func sendMouseMove(x: Float, y: Float) {
        let dx = pointerDelta(x)
        let dy = pointerDelta(y)
        guard dx != 0 || dy != 0,
              let source = CGEventSource(stateID: .hidSystemState),
              let location = CGEvent(source: nil)?.location else { return }
        let target = CGPoint(x: location.x + dx, y: location.y - dy)
        let type: CGEventType
        let button: CGMouseButton
        if primaryMouseButtonDown {
            type = .leftMouseDragged
            button = .left
        } else if secondaryMouseButtonDown {
            type = .rightMouseDragged
            button = .right
        } else {
            type = .mouseMoved
            button = .left
        }
        CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: target, mouseButton: button)?.post(tap: .cghidEventTap)
    }

    private func pointerDelta(_ value: Float) -> CGFloat {
        let magnitude = abs(value)
        guard magnitude > pointerDeadzone else { return 0 }
        let normalized = (magnitude - pointerDeadzone) / (1 - pointerDeadzone)
        let curved = normalized * normalized
        return CGFloat(value < 0 ? -curved : curved) * pointerSensitivity.maxStep
    }

    private func toggleProfile() {
        let defaults = UserDefaults.standard
        let storedProfile = defaults.string(forKey: MappingProfile.currentProfileKey).flatMap(MappingProfile.init(rawValue:))
        let currentProfile = storedProfile ?? MappingProfile.current(defaults: defaults) ?? .codex
        let targetProfile: MappingProfile = currentProfile == .mouse ? .codex : .mouse
        targetProfile.apply(defaults: defaults)
        defaults.synchronize()
        mappingStore.notifyExternalChange()
        DistributedNotificationCenter.default().post(name: ConfigCLI.notificationName, object: nil, userInfo: nil)
        AppLog.shared.log("Switched profile: \(currentProfile.displayName) -> \(targetProfile.displayName)", level: .info)
    }

    private func cyclePointerSensitivity() {
        pointerSensitivity = pointerSensitivity.next
        UserDefaults.standard.set(pointerSensitivity.rawValue, forKey: PointerSensitivity.defaultsKey)
        UserDefaults.standard.synchronize()
        AppLog.shared.log("Pointer sensitivity: \(pointerSensitivity.displayName)", level: .info)
    }

    private func performAction(_ action: MappingAction, input: ControlInput, value: Float) {
        if config.debug {
            AppLog.shared.log("Action: \(input.label) -> \(action.label) (enabled=\(isEnabled))", level: .debug)
        }
        executeAction(action, label: input.label, diagnosticKey: input.label, value: value)
    }

    private func performRadialAction(_ action: MappingAction, direction: RadialDirection) {
        if config.debug {
            AppLog.shared.log("Radial: \(direction.label) -> \(action.label)", level: .debug)
        }
        executeAction(action, label: "Radial \(direction.label)", diagnosticKey: direction.label, value: 1.0)
    }

    private func performHotCommandAction(_ item: HotCommandItem, index: Int) {
        let label = item.displayLabel.isEmpty ? "Hot Command \(index + 1)" : item.displayLabel
        if config.debug {
            AppLog.shared.log("Hot: \(label) -> \(item.action.label)", level: .debug)
        }
        executeAction(item.action, label: "Hot \(label)", diagnosticKey: "Hot\(index + 1)", value: 1.0)
    }

    private func executeAction(_ action: MappingAction, label: String, diagnosticKey: String, value: Float) {
        switch action {
        case .combo(let combo):
            sendCombo(combo, label: "\(label) -> \(combo.humanReadable)", diagnosticKey: diagnosticKey)
        case .spaceLeft:
            if !switchSpace(direction: "prev") && !switchSpaceCgs(direction: "prev") {
                let fallback = KeyCombo(key: "Left", modifiers: [.control])
                sendCombo(fallback, label: "\(label) -> \(fallback.humanReadable)", diagnosticKey: diagnosticKey)
            }
        case .spaceRight:
            if !switchSpace(direction: "next") && !switchSpaceCgs(direction: "next") {
                let fallback = KeyCombo(key: "Right", modifiers: [.control])
                sendCombo(fallback, label: "\(label) -> \(fallback.humanReadable)", diagnosticKey: diagnosticKey)
            }
        case .windowCycle:
            if config.useCgs && skyLight.focusNextWindowInCurrentSpace(debug: config.debug) {
                if config.debug {
                    AppLog.shared.log("CGS focus next window: ok", level: .debug)
                }
            } else {
                let fallback = KeyCombo(key: "F4", modifiers: [.control])
                sendCombo(fallback, label: "\(label) -> \(fallback.humanReadable)", diagnosticKey: diagnosticKey)
            }
        case .toggleEnabled:
            if config.debug {
                AppLog.shared.log("Toggle enabled -> \(!isEnabled)", level: .debug)
            }
            setEnabled(!isEnabled)
        case .radialMenu:
            radialMenuController.toggle()
            if radialMenuController.isVisible {
                resetPressedState()
            }
        case .hotCommandsMenu:
            hotCommandController.toggle()
            if hotCommandController.isVisible {
                resetPressedState()
            }
        case .notificationBrowser:
            notificationBrowserController.toggle()
            if notificationBrowserController.isVisible {
                resetPressedState()
            }
        case .command(let command):
            runCommand(command)
        case .insertText(let text):
            sendText(text, label: label, diagnosticKey: diagnosticKey)
        case .mouseMove:
            break
        case .primaryClick:
            sendMouseClick(.left)
        case .secondaryClick:
            sendMouseClick(.right)
        case .toggleProfile:
            toggleProfile()
        case .cyclePointerSensitivity:
            cyclePointerSensitivity()
        case .scrollY:
            if abs(value) < scrollDeadzone { return }
            let scaled = Int32(value * Float(scrollMaxStep))
            if scaled != 0 {
                sendScroll(deltaY: scaled)
            }
        case .none:
            break
        }
    }

    private func switchSpace(direction: String) -> Bool {
        guard config.useYabai else { return false }
        guard let path = yabaiPath else {
            if config.debug {
                AppLog.shared.log("Yabai not found; fallback to key combo.", level: .debug)
            }
            return false
        }
        let result = runProcess(path: path, arguments: ["-m", "space", "--focus", direction])
        if config.debug {
            AppLog.shared.log("Yabai switch \(direction): \(result ? "ok" : "failed")", level: .debug)
        }
        return result
    }

    private func switchSpaceCgs(direction: String) -> Bool {
        guard config.useCgs else { return false }
        let result = skyLight.switchSpace(direction: direction, desktopsOnly: config.cgsDesktopsOnly, debug: config.debug)
        if config.debug {
            AppLog.shared.log("CGS switch \(direction): \(result ? "ok" : "failed")", level: .debug)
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
            if config.debug {
                AppLog.shared.log("Process error: \(error)", level: .warning)
            }
            return false
        }
    }

    private func runCommand(_ command: String) {
        let trimmed = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            if config.debug {
                AppLog.shared.log("Command empty; skipping.", level: .debug)
            }
            return
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", trimmed]
        do {
            try process.run()
        } catch {
            AppLog.shared.log("Command failed: \(error)", level: .warning)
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
                AppLog.shared.log("Diagnostic: press \(diagnosticOrder[diagnosticIndex])", level: .info)
            } else {
                AppLog.shared.log("Diagnostic: complete", level: .info)
            }
        } else {
            AppLog.shared.log("Diagnostic: got \(expected), expected \(diagnosticOrder[diagnosticIndex])", level: .warning)
        }
    }

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        if config.debug {
            AppLog.shared.log("Enabled set to \(enabled ? "on" : "off")", level: .debug)
        }
        if !enabled {
            resetPressedState()
        }
        onEnabledChanged?(enabled)
    }

    private func shouldHandleInput(_ input: ControlInput) -> Bool {
        if radialMenuController.isVisible {
            let action = mappingStore.action(for: input)
            return action == .radialMenu
        }
        if hotCommandController.isVisible {
            let action = mappingStore.action(for: input)
            return action == .hotCommandsMenu
        }
        if notificationBrowserController.isVisible {
            let action = mappingStore.action(for: input)
            return action == .notificationBrowser
        }
        if isEnabled {
            return true
        }
        let action = mappingStore.action(for: input)
        if case .toggleEnabled = action {
            return true
        }
        if config.debug {
            let now = Date()
            let shouldLog: Bool
            if let lastTime = lastIgnoredLogTime, let lastInput = lastIgnoredInput {
                shouldLog = lastInput != input || now.timeIntervalSince(lastTime) > 1.0
            } else {
                shouldLog = true
            }
            if shouldLog {
                AppLog.shared.log("Ignored: \(input.label) while disabled (action=\(action.label))", level: .debug)
                lastIgnoredInput = input
                lastIgnoredLogTime = now
            }
        }
        return false
    }

    private func resetPressedState() {
        if let button = leftTriggerMouseButton {
            sendMouseButton(button, isDown: false)
            leftTriggerMouseButton = nil
        }
        if let button = rightTriggerMouseButton {
            sendMouseButton(button, isDown: false)
            rightTriggerMouseButton = nil
        }
        leftTriggerPressed = false
        rightTriggerPressed = false
        leftShoulderPressed = false
        rightShoulderPressed = false
        aPressed = false
        bPressed = false
        l3Pressed = false
        r3Pressed = false
        startPressed = false
        dpadUpPressed = false
        dpadDownPressed = false
        dpadLeftPressed = false
        dpadRightPressed = false
        voicePressed = false
        selectPressed = false
        xPressed = false
    }
}

private func runRadialFocusTest(delegateHolder: inout AnyObject?) -> Never {
    final class RadialFocusTestDelegate: NSObject, NSApplicationDelegate {
        private let controller = RadialMenuController(store: RadialMenuStore())

        func applicationDidFinishLaunching(_ notification: Notification) {
            let before = NSWorkspace.shared.frontmostApplication
            controller.show()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [self] in
                let during = NSWorkspace.shared.frontmostApplication
                controller.cancel()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    let after = NSWorkspace.shared.frontmostApplication
                    let beforeID = Self.appIdentifier(before)
                    let duringID = Self.appIdentifier(during)
                    let afterID = Self.appIdentifier(after)
                    let passed = beforeID == duringID && beforeID == afterID
                    print("Radial focus test before=\(beforeID) during=\(duringID) after=\(afterID) result=\(passed ? "pass" : "fail")")
                    fflush(stdout)
                    exit(passed ? 0 : 2)
                }
            }
        }

        private static func appIdentifier(_ app: NSRunningApplication?) -> String {
            app?.bundleIdentifier ?? app?.localizedName ?? "unknown"
        }
    }

    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = RadialFocusTestDelegate()
    delegateHolder = delegate
    app.delegate = delegate
    app.run()
    fatalError("NSApplication.run returned unexpectedly")
}

private func runHotCommandFocusTest(delegateHolder: inout AnyObject?) -> Never {
    final class HotCommandFocusTestDelegate: NSObject, NSApplicationDelegate {
        private let controller = HotCommandController(store: HotCommandStore())

        func applicationDidFinishLaunching(_ notification: Notification) {
            let before = NSWorkspace.shared.frontmostApplication
            controller.show()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [self] in
                let during = NSWorkspace.shared.frontmostApplication
                controller.cancel()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    let after = NSWorkspace.shared.frontmostApplication
                    let beforeID = Self.appIdentifier(before)
                    let duringID = Self.appIdentifier(during)
                    let afterID = Self.appIdentifier(after)
                    let passed = beforeID == duringID && beforeID == afterID
                    print("Hot commands focus test before=\(beforeID) during=\(duringID) after=\(afterID) result=\(passed ? "pass" : "fail")")
                    fflush(stdout)
                    exit(passed ? 0 : 2)
                }
            }
        }

        private static func appIdentifier(_ app: NSRunningApplication?) -> String {
            app?.bundleIdentifier ?? app?.localizedName ?? "unknown"
        }
    }

    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = HotCommandFocusTestDelegate()
    delegateHolder = delegate
    app.delegate = delegate
    app.run()
    fatalError("NSApplication.run returned unexpectedly")
}

let arguments = CommandLine.arguments
var menuBarDelegate: AnyObject?
var singleInstanceLock: SingleInstanceLock?
if arguments.contains("--radial-focus-test") {
    runRadialFocusTest(delegateHolder: &menuBarDelegate)
}
if arguments.contains("--hot-focus-test") {
    runHotCommandFocusTest(delegateHolder: &menuBarDelegate)
}
if UpdateCLI.runIfRequested() {
    exit(0)
}
if AddHotCommandCLI.runIfRequested() {
    exit(0)
}
if RemoveHotCommandCLI.runIfRequested() {
    exit(0)
}
if ConfigCLI.runIfRequested() {
    exit(0)
}

singleInstanceLock = SingleInstanceLock()
if singleInstanceLock == nil {
    let runningApp = NSRunningApplication.runningApplications(withBundleIdentifier: "com.innoiso.mashdeck").first
    runningApp?.activate(options: [.activateIgnoringOtherApps])
    fputs("MashDeck is already running; refusing to start a second mapper.\n", stderr)
    exit(0)
}

let isAppBundle = Bundle.main.bundleURL.pathExtension == "app"
let useAppDefaults = isAppBundle && !arguments.contains("--no-app-defaults")
let config = ControllerConfig.fromArguments(appDefaults: useAppDefaults)
let mappingStore = MappingStore()
let mapper = ControllerMapper(config: config, mappingStore: mappingStore)
let useMenuBar = arguments.contains("--menu-bar") || (isAppBundle && !arguments.contains("--no-menu-bar"))

if useMenuBar {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    final class AppDelegate: NSObject, NSApplicationDelegate {
        private let mapper: ControllerMapper
        private let mappingStore: MappingStore
        private var menuApp: MenuBarApp?

        init(mapper: ControllerMapper, mappingStore: MappingStore) {
            self.mapper = mapper
            self.mappingStore = mappingStore
        }

        func applicationDidFinishLaunching(_ notification: Notification) {
            let menuApp = MenuBarApp(mapper: mapper, mappingStore: mappingStore)
            menuApp.start()
            self.menuApp = menuApp
        }
    }

    let appDelegate = AppDelegate(mapper: mapper, mappingStore: mappingStore)
    menuBarDelegate = appDelegate
    app.delegate = appDelegate
    app.run()
} else {
    mapper.start()
    DispatchQueue.main.async {
        // Keep the run loop alive for controller events.
    }
    RunLoop.main.run()
}
