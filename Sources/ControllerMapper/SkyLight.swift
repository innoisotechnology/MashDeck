import Foundation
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
                AppLog.shared.log("CGS unavailable; missing symbols.", level: .warning)
            }
            return false
        }

        guard let displayUUID = mainDisplayUUID() else {
            if debug {
                AppLog.shared.log("CGS failed to get display UUID.", level: .warning)
            }
            return false
        }

        let conn = mainConnectionID()
        guard let spacesInfo = copyManagedDisplaySpaces(conn) as? [[String: Any]] else {
            if debug {
                AppLog.shared.log("CGS failed to read managed display spaces.", level: .warning)
            }
            return false
        }

        guard let displayInfo = spacesInfo.first(where: {
            ($0["Display Identifier"] as? String) == displayUUID
        }) else {
            if debug {
                AppLog.shared.log("CGS display info not found for UUID.", level: .warning)
            }
            return false
        }

        guard let spaces = displayInfo["Spaces"] as? [[String: Any]] else {
            if debug {
                AppLog.shared.log("CGS spaces list not found.", level: .warning)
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
            AppLog.shared.log("CGS current space: \(current)", level: .debug)
            AppLog.shared.log("CGS space types: \(filteredSpaces.compactMap { spaceType(from: $0) })", level: .debug)
            AppLog.shared.log("CGS spaces: \(spaceIDs)", level: .debug)
        }

        guard let currentIndex = spaceIDs.firstIndex(of: current) else {
            if debug {
                AppLog.shared.log("CGS current space not found in list.", level: .warning)
            }
            return false
        }

        if spaceIDs.count < 2 {
            if debug {
                AppLog.shared.log("CGS only one space available.", level: .debug)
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
            AppLog.shared.log("CGS target index \(targetIndex) of \(spaceIDs.count)", level: .debug)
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
                AppLog.shared.log("CGS window focus unavailable; missing symbols.", level: .warning)
            }
            return false
        }

        guard let displayUUID = mainDisplayUUID() else {
            if debug {
                AppLog.shared.log("CGS failed to get display UUID.", level: .warning)
            }
            return false
        }

        let conn = mainConnectionID()
        let currentSpace = getCurrentSpace(conn, displayUUID as CFString)

        guard let windowInfoList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            if debug {
                AppLog.shared.log("CGS failed to read window list.", level: .warning)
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
                AppLog.shared.log("CGS no window candidates found.", level: .debug)
            }
            return false
        }

        let windowIDs = candidates.map { NSNumber(value: $0.id) } as CFArray
        guard let spacesForWindows = copySpacesForWindows(conn, 0x7, windowIDs) as? [NSArray] else {
            if debug {
                AppLog.shared.log("CGS failed to map windows to spaces.", level: .warning)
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
            AppLog.shared.log("CGS windows in space \(currentSpace):", level: .debug)
            for (idx, window) in windowsInSpace.enumerated() {
                let title = window.title.isEmpty ? "(untitled)" : window.title
                AppLog.shared.log("  [\(idx)] id=\(window.id) pid=\(window.pid) owner=\(window.owner) title=\(title)", level: .debug)
            }
        }

        guard windowsInSpace.count > 1 else {
            if debug {
                AppLog.shared.log("CGS only one window in space.", level: .debug)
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
