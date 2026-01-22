import Foundation
import GameController
import ApplicationServices

final class ControllerMapper {
    private var leftTriggerPressed = false
    private var rightTriggerPressed = false
    private var rightShoulderPressed = false
    private let triggerThreshold: Float = 0.6

    func start() {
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
            GCController.controllers().forEach { configure($0) }
        }
    }

    @objc private func controllerDidConnect(_ notification: Notification) {
        guard let controller = notification.object as? GCController else { return }
        print("Connected: \(controller.vendorName ?? "Controller")")
        configure(controller)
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

        gamepad.leftTrigger.valueChangedHandler = { [weak self] _, value, _ in
            self?.handleTrigger(value: value, isLeft: true)
        }

        gamepad.rightTrigger.valueChangedHandler = { [weak self] _, value, _ in
            self?.handleTrigger(value: value, isLeft: false)
        }

        gamepad.rightShoulder.valueChangedHandler = { [weak self] _, value, pressed in
            self?.handleRightShoulder(value: value, pressed: pressed)
        }

        print("Mapped: L2->Ctrl+Left, R2->Ctrl+Right, R1->Option+F1")
    }

    private func handleTrigger(value: Float, isLeft: Bool) {
        if isLeft {
            if value > triggerThreshold && !leftTriggerPressed {
                leftTriggerPressed = true
                sendCombo(keyCode: 123, flags: .maskControl)
            } else if value < (triggerThreshold * 0.5) {
                leftTriggerPressed = false
            }
        } else {
            if value > triggerThreshold && !rightTriggerPressed {
                rightTriggerPressed = true
                sendCombo(keyCode: 124, flags: .maskControl)
            } else if value < (triggerThreshold * 0.5) {
                rightTriggerPressed = false
            }
        }
    }

    private func handleRightShoulder(value: Float, pressed: Bool) {
        if pressed || value > 0.5 {
            guard !rightShoulderPressed else { return }
            rightShoulderPressed = true
            sendCombo(keyCode: 122, flags: .maskAlternate)
        } else {
            rightShoulderPressed = false
        }
    }

    private func sendCombo(keyCode: CGKeyCode, flags: CGEventFlags) {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
        keyDown?.flags = flags
        keyDown?.post(tap: .cghidEventTap)

        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        keyUp?.flags = flags
        keyUp?.post(tap: .cghidEventTap)
    }
}

let mapper = ControllerMapper()
mapper.start()
DispatchQueue.main.async {
    // Keep the run loop alive for controller events.
}
RunLoop.main.run()
