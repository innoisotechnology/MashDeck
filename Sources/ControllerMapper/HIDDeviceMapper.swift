import AppKit
import Foundation
import IOKit.hid
import os.log

/// Converts raw reports from one configured HID device into ordinary MashDeck
/// inputs. Device-specific report layouts and suppression behavior belong in
/// HIDDeviceConfiguration values, not in this engine.
final class HIDDeviceMapper {
    private static let systemDefinedEventType = CGEventType(rawValue: 14)!
    private static let systemLog = OSLog(subsystem: "com.innoiso.mashdeck", category: "HIDMapper")

    private let configuration: HIDDeviceConfiguration
    private let debug: Bool
    private let onInput: (ControlInput, Bool, Float) -> Void
    private let manager: IOHIDManager
    private let reportBuffer: UnsafeMutablePointer<UInt8>
    private var device: IOHIDDevice?
    private var previousReports: [UInt32: [UInt8]] = [:]
    private var eventTap: CFMachPort?
    private var eventTapSource: CFRunLoopSource?
    private let suppressionLock = NSLock()
    private var transientSuppressions: [HIDEventSuppression: Date] = [:]
    private var started = false

    init(
        configuration: HIDDeviceConfiguration,
        debug: Bool,
        onInput: @escaping (ControlInput, Bool, Float) -> Void
    ) {
        self.configuration = configuration
        self.debug = debug
        self.onInput = onInput
        self.manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        self.reportBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: configuration.maximumReportLength)
    }

    var statusSummary: String {
        let deviceState = device == nil ? "detached" : "attached"
        let tapState: String
        if let eventTap {
            tapState = CGEvent.tapIsEnabled(tap: eventTap) ? "enabled" : "disabled"
        } else {
            tapState = requiresEventTap ? "not installed" : "not required"
        }
        return "\(configuration.name): \(deviceState), event tap \(tapState)"
    }

    deinit {
        stop()
        reportBuffer.deallocate()
    }

    func start() {
        guard !started else { return }
        started = true

        let matching: [String: Any] = [
            kIOHIDVendorIDKey as String: configuration.vendorID,
            kIOHIDProductIDKey as String: configuration.productID
        ]
        IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)

        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { context, _, _, device in
            guard let context else { return }
            Unmanaged<HIDDeviceMapper>.fromOpaque(context).takeUnretainedValue().attach(device)
        }, context)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, { context, _, _, device in
            guard let context else { return }
            Unmanaged<HIDDeviceMapper>.fromOpaque(context).takeUnretainedValue().detach(device)
        }, context)

        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        let result = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        guard result == kIOReturnSuccess else {
            log("\(configuration.name) HID manager open failed: \(result)", level: .warning)
            return
        }

        installEventTapIfNeeded()
        if let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> {
            for device in devices {
                attach(device)
            }
        }
        log(
            "\(configuration.name) HID mapper started (VID \(configuration.vendorID), PID \(configuration.productID))",
            level: .info
        )
    }

    func stop() {
        guard started else { return }
        started = false
        if let device {
            IOHIDDeviceUnscheduleFromRunLoop(device, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
            IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        device = nil
        previousReports.removeAll()
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        removeEventTap()
    }

    private func attach(_ device: IOHIDDevice) {
        guard self.device == nil || self.device !== device else { return }
        if let currentDevice = self.device {
            detach(currentDevice)
        }

        let result = IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
        guard result == kIOReturnSuccess else {
            log("\(configuration.name) HID device open failed: \(result)", level: .warning)
            return
        }
        self.device = device
        previousReports.removeAll()
        IOHIDDeviceRegisterInputReportCallback(
            device,
            reportBuffer,
            configuration.maximumReportLength,
            { context, _, _, _, reportID, report, reportLength in
                guard let context else { return }
                let mapper = Unmanaged<HIDDeviceMapper>.fromOpaque(context).takeUnretainedValue()
                mapper.handle(reportID: reportID, report: report, length: reportLength)
            },
            Unmanaged.passUnretained(self).toOpaque()
        )
        IOHIDDeviceScheduleWithRunLoop(device, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        log("\(configuration.name) attached", level: .info)
    }

    private func detach(_ device: IOHIDDevice) {
        guard self.device === device else { return }
        IOHIDDeviceUnscheduleFromRunLoop(device, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
        self.device = nil
        previousReports.removeAll()
        log("\(configuration.name) detached", level: .info)
    }

    private func handle(reportID: UInt32, report: UnsafeMutablePointer<UInt8>, length: CFIndex) {
        guard length > 0 else { return }
        if debug {
            let bytes = (0..<min(Int(length), 8)).map { String(format: "%02X", report[$0]) }.joined(separator: " ")
            log("\(configuration.name) report id=\(reportID) bytes=\(bytes)", level: .debug)
        }

        let payloadOffset = report[0] == UInt8(reportID) ? 1 : 0
        let payloadLength = Int(length) - payloadOffset
        guard payloadLength > 0 else { return }
        let payload = Array(UnsafeBufferPointer(start: report.advanced(by: payloadOffset), count: payloadLength))
        let previousPayload = previousReports[reportID] ?? []

        for binding in configuration.bindings where binding.reportID == reportID {
            guard payload.indices.contains(binding.byteIndex) else { continue }
            let wasPressed = previousPayload.indices.contains(binding.byteIndex)
                && previousPayload[binding.byteIndex] & binding.mask != 0
            let isPressed = payload[binding.byteIndex] & binding.mask != 0
            guard wasPressed != isPressed else { continue }

            if let input = binding.input {
                emit(input, label: binding.label, pressed: isPressed)
            }
            if let suppression = binding.suppression {
                activateTransientSuppression(suppression)
            }
        }
        previousReports[reportID] = payload
    }

    private func emit(_ input: ControlInput, label: String, pressed: Bool) {
        if debug {
            log("\(configuration.name) input: \(label) -> \(input.label) \(pressed ? "pressed" : "released")", level: .debug)
        }
        DispatchQueue.main.async { [onInput] in
            onInput(input, pressed, pressed ? 1 : 0)
        }
    }

    private var requiresEventTap: Bool {
        !configuration.suppressedSystemDefinedKeyTypes.isEmpty
            || configuration.bindings.contains { $0.suppression != nil }
    }

    private func installEventTapIfNeeded() {
        guard requiresEventTap else { return }

        var mask: CGEventMask = 0
        if !configuration.suppressedSystemDefinedKeyTypes.isEmpty
            || configuration.bindings.contains(where: { $0.suppression == .systemDefined }) {
            mask |= CGEventMask(1) << Self.systemDefinedEventType.rawValue
        }
        if configuration.bindings.contains(where: { $0.suppression == .secondaryClick }) {
            mask |= CGEventMask(1) << CGEventType.rightMouseDown.rawValue
            mask |= CGEventMask(1) << CGEventType.rightMouseUp.rawValue
        }

        let context = Unmanaged.passUnretained(self).toOpaque()
        eventTap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, context in
                guard let context else { return Unmanaged.passUnretained(event) }
                let mapper = Unmanaged<HIDDeviceMapper>.fromOpaque(context).takeUnretainedValue()
                return mapper.filter(type: type, event: event)
            },
            userInfo: context
        )
        guard let eventTap else {
            log("\(configuration.name) event tap could not be installed; original events may pass through", level: .warning)
            return
        }
        eventTapSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
        if let eventTapSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), eventTapSource, CFRunLoopMode.commonModes)
        }
        CGEvent.tapEnable(tap: eventTap, enable: true)
        log("\(configuration.name) event tap installed", level: .info)
    }

    private func removeEventTap() {
        if let eventTapSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), eventTapSource, CFRunLoopMode.commonModes)
        }
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
        }
        eventTapSource = nil
        eventTap = nil
    }

    private func activateTransientSuppression(_ suppression: HIDEventSuppression) {
        suppressionLock.lock()
        transientSuppressions[suppression] = Date().addingTimeInterval(0.35)
        suppressionLock.unlock()
    }

    private func filter(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
                log("\(configuration.name) event tap re-enabled after macOS disabled it", level: .warning)
            }
            return Unmanaged.passUnretained(event)
        }

        if type == Self.systemDefinedEventType, shouldAlwaysSuppressSystemDefinedEvent(event) {
            return nil
        }
        if type == Self.systemDefinedEventType, hasActiveSuppression(.systemDefined) {
            return nil
        }
        if (type == .rightMouseDown || type == .rightMouseUp), hasActiveSuppression(.secondaryClick) {
            return nil
        }
        return Unmanaged.passUnretained(event)
    }

    private func hasActiveSuppression(_ suppression: HIDEventSuppression) -> Bool {
        suppressionLock.lock()
        defer { suppressionLock.unlock() }
        guard let deadline = transientSuppressions[suppression] else { return false }
        if deadline >= Date() {
            return true
        }
        transientSuppressions.removeValue(forKey: suppression)
        return false
    }

    private func shouldAlwaysSuppressSystemDefinedEvent(_ event: CGEvent) -> Bool {
        guard device != nil, let appKitEvent = NSEvent(cgEvent: event) else { return false }
        let data1 = Int64(appKitEvent.data1)
        let keyType = Int((data1 >> 16) & 0xFFFF)
        return configuration.suppressedSystemDefinedKeyTypes.contains(keyType)
    }

    private func log(_ message: String, level: AppLog.Level) {
        AppLog.shared.log(message, level: level)
        let type: OSLogType
        switch level {
        case .debug:
            type = .debug
        case .info:
            type = .default
        case .warning:
            type = .error
        case .error:
            type = .fault
        }
        os_log("%{public}@", log: Self.systemLog, type: type, message)
    }
}
