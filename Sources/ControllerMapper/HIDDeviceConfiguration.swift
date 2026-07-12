import Foundation

enum HIDEventSuppression: String, Codable, Hashable {
    case systemDefined
    case secondaryClick
}

struct HIDReportBinding: Codable {
    let reportID: UInt32
    let byteIndex: Int
    let mask: UInt8
    let label: String
    let input: ControlInput?
    let suppression: HIDEventSuppression?
}

struct HIDDeviceConfiguration: Codable {
    let name: String
    let vendorID: Int
    let productID: Int
    let maximumReportLength: Int
    let bindings: [HIDReportBinding]

    /// System-defined key types that should always be consumed while this
    /// device is attached. This avoids a race between the raw HID callback and
    /// the corresponding AppKit media-key event.
    let suppressedSystemDefinedKeyTypes: Set<Int>

}
