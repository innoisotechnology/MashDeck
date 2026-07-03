import Foundation
import AppKit

enum ConfigCLI {
    static let notificationName = Notification.Name("com.innoiso.mashdeck.configUpdated")

    static func runIfRequested() -> Bool {
        let args = CommandLine.arguments
        guard args.count >= 2, args[1] == "config" else { return false }
        do {
            try run(Array(args.dropFirst(2)))
            return true
        } catch {
            fputs("Error: \(error)\n", stderr)
            printUsage()
            exit(1)
        }
    }

    private static func run(_ rawArgs: [String]) throws {
        var args = rawArgs
        var shouldNotify = true
        let domain = extractOption("--domain", from: &args) ?? "com.innoiso.mashdeck"
        if args.contains("--no-notify") {
            shouldNotify = false
            args.removeAll { $0 == "--no-notify" }
        }

        let defaults = try CLIUserDefaults.open(domain: domain)

        guard let command = args.first else {
            throw CLIError("Missing command")
        }
        let tail = Array(args.dropFirst())

        switch command {
        case "show":
            let payload = exportPayload(defaults: defaults)
            let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
            if let string = String(data: data, encoding: .utf8) {
                print(string)
            }
        case "export":
            guard let path = tail.first else { throw CLIError("export requires a path") }
            let payload = exportPayload(defaults: defaults)
            let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
            try write(data: data, to: path)
        case "apply":
            guard let path = tail.first else { throw CLIError("apply requires a path or - for stdin") }
            let data = try readData(from: path)
            let object = try JSONSerialization.jsonObject(with: data, options: [])
            try applyPayload(object, defaults: defaults)
            defaults.synchronize()
            if shouldNotify { notifyConfigUpdated() }
        case "set":
            try handleSet(tail, defaults: defaults)
            defaults.synchronize()
            if shouldNotify { notifyConfigUpdated() }
        case "reset":
            try handleReset(tail, defaults: defaults)
            defaults.synchronize()
            if shouldNotify { notifyConfigUpdated() }
        case "profile":
            try handleProfile(tail, defaults: defaults)
            defaults.synchronize()
            if shouldNotify { notifyConfigUpdated() }
        case "profiles":
            print(MappingProfile.allCases.map(\.listingLine).joined(separator: "\n"))
        case "notify":
            notifyConfigUpdated()
        case "help", "-h", "--help":
            printUsage()
        default:
            throw CLIError("Unknown command: \(command)")
        }
    }

    private static func handleSet(_ args: [String], defaults: UserDefaults) throws {
        guard args.count >= 1 else { throw CLIError("set requires a target") }
        let target = args[0]
        let tail = Array(args.dropFirst())
        let mappingStore = MappingStore(defaults: defaults)
        let radialStore = RadialMenuStore(defaults: defaults)
        let hotStore = HotCommandStore(defaults: defaults)

        switch target {
        case "mapping":
            guard tail.count >= 2 else {
                throw CLIError("set mapping requires <input> <action>")
            }
            guard let input = parseControlInput(tail[0]) else {
                throw CLIError("Unknown input: \(tail[0])")
            }
            let actionValue = tail[1]
            guard let action = MappingAction.fromStorage(actionValue) else {
                throw CLIError("Invalid action: \(actionValue)")
            }
            mappingStore.setAction(action, for: input)
        case "radial":
            guard tail.count >= 3 else {
                throw CLIError("set radial requires <action|label|icon|color|image> <direction> <value>")
            }
            let kind = tail[0]
            guard let direction = parseDirection(tail[1]) else {
                throw CLIError("Unknown direction: \(tail[1])")
            }
            let value = tail[2]
            switch kind {
            case "action":
                guard let action = MappingAction.fromStorage(value) else {
                    throw CLIError("Invalid action: \(value)")
                }
                radialStore.setAction(action, for: direction)
            case "label":
                radialStore.setLabel(value, for: direction)
            case "icon":
                radialStore.setIcon(value, for: direction)
            case "color":
                guard let color = NSColor(hex: value) else { throw CLIError("Invalid color: \(value)") }
                radialStore.setColor(color, for: direction)
            case "image":
                radialStore.setImagePath(value, for: direction)
            default:
                throw CLIError("Unknown radial field: \(kind)")
            }
        case "hot-commands":
            guard let path = tail.first else { throw CLIError("set hot-commands requires a path or - for stdin") }
            let data = try readData(from: path)
            let object = try JSONSerialization.jsonObject(with: data, options: [])
            let items = try parseHotCommands(object)
            hotStore.setItems(items)
        default:
            throw CLIError("Unknown set target: \(target)")
        }
    }

    private static func handleReset(_ args: [String], defaults: UserDefaults) throws {
        guard let target = args.first else { throw CLIError("reset requires a target") }
        let mappingStore = MappingStore(defaults: defaults)
        let radialStore = RadialMenuStore(defaults: defaults)
        let hotStore = HotCommandStore(defaults: defaults)

        switch target {
        case "mappings":
            mappingStore.resetToDefaults()
        case "radial":
            radialStore.resetToDefaults()
        case "hot-commands":
            hotStore.resetToDefaults()
        case "all":
            mappingStore.resetToDefaults()
            radialStore.resetToDefaults()
            hotStore.resetToDefaults()
        default:
            throw CLIError("Unknown reset target: \(target)")
        }
    }

    private static func handleProfile(_ args: [String], defaults: UserDefaults) throws {
        guard let rawName = args.first else { throw CLIError("profile requires a name") }
        guard let profile = MappingProfile.named(rawName) else {
            let names = MappingProfile.allCases.map(\.rawValue).joined(separator: ", ")
            throw CLIError("Unknown profile: \(rawName). Available profiles: \(names)")
        }
        profile.apply(defaults: defaults)
        print("Applied \(profile.displayName) profile")
    }

    private static func exportPayload(defaults: UserDefaults) -> [String: Any] {
        let mappingStore = MappingStore(defaults: defaults)
        let radialStore = RadialMenuStore(defaults: defaults)
        let hotStore = HotCommandStore(defaults: defaults)

        let mappingPayload = ControlInput.allCases.reduce(into: [String: String]()) { result, input in
            result[input.rawValue] = mappingStore.action(for: input).storageValue
        }
        let radialActions = RadialDirection.allCases.reduce(into: [String: String]()) { result, direction in
            result[String(direction.rawValue)] = radialStore.action(for: direction).storageValue
        }
        let radialLabels = RadialDirection.allCases.reduce(into: [String: String]()) { result, direction in
            result[String(direction.rawValue)] = radialStore.label(for: direction)
        }
        let radialIcons = RadialDirection.allCases.reduce(into: [String: String]()) { result, direction in
            result[String(direction.rawValue)] = radialStore.icon(for: direction)
        }
        let radialColors = RadialDirection.allCases.reduce(into: [String: String]()) { result, direction in
            let color = radialStore.color(for: direction) ?? NSColor.systemTeal
            result[String(direction.rawValue)] = color.hexString
        }
        let radialImages = RadialDirection.allCases.reduce(into: [String: String]()) { result, direction in
            result[String(direction.rawValue)] = radialStore.imagePath(for: direction) ?? ""
        }
        let hotCommands = hotStore.items().map { item in
            [
                "label": item.label,
                "action": item.action.storageValue
            ]
        }
        return [
            "mappings": mappingPayload,
            "radial": [
                "actions": radialActions,
                "labels": radialLabels,
                "icons": radialIcons,
                "colors": radialColors,
                "images": radialImages
            ],
            "hotCommands": hotCommands
        ]
    }

    private static func applyPayload(_ object: Any, defaults: UserDefaults) throws {
        let mappingStore = MappingStore(defaults: defaults)
        let radialStore = RadialMenuStore(defaults: defaults)
        let hotStore = HotCommandStore(defaults: defaults)

        if let legacy = object as? [String: String] {
            let actions = actionsFromMap(legacy)
            if !actions.isEmpty { mappingStore.setActions(actions) }
            return
        }
        guard let dict = object as? [String: Any] else {
            throw CLIError("Invalid payload: expected object")
        }
        let actions = actionsFromMap(dict["mappings"] as? [String: String] ?? [:])
        let radialDict = dict["radial"] as? [String: Any] ?? [:]
        let radialActions = radialActionsFromMap(radialDict["actions"] as? [String: String] ?? [:])
        let radialLabels = radialLabelsFromMap(radialDict["labels"] as? [String: String] ?? [:])
        let radialIcons = radialIconsFromMap(radialDict["icons"] as? [String: String] ?? [:])
        let radialColors = radialColorsFromMap(radialDict["colors"] as? [String: String] ?? [:])
        let radialImages = radialImagesFromMap(radialDict["images"] as? [String: String] ?? [:])
        let hotCommands = try parseHotCommands(dict["hotCommands"])

        if !actions.isEmpty { mappingStore.setActions(actions) }
        if !radialActions.isEmpty { radialStore.setActions(radialActions) }
        if !radialLabels.isEmpty { radialStore.setLabels(radialLabels) }
        if !radialIcons.isEmpty { radialStore.setIcons(radialIcons) }
        if !radialColors.isEmpty { radialStore.setColors(radialColors) }
        if !radialImages.isEmpty { radialStore.setImagePaths(radialImages) }
        if !hotCommands.isEmpty { hotStore.setItems(hotCommands) }
    }

    private static func actionsFromMap(_ map: [String: String]) -> [ControlInput: MappingAction] {
        var result: [ControlInput: MappingAction] = [:]
        for (key, value) in map {
            guard let input = ControlInput(rawValue: key), let action = MappingAction.fromStorage(value) else { continue }
            result[input] = action
        }
        return result
    }

    private static func radialActionsFromMap(_ map: [String: String]) -> [RadialDirection: MappingAction] {
        var result: [RadialDirection: MappingAction] = [:]
        for (key, value) in map {
            guard let raw = Int(key), let direction = RadialDirection(rawValue: raw), let action = MappingAction.fromStorage(value) else { continue }
            result[direction] = action
        }
        return result
    }

    private static func radialLabelsFromMap(_ map: [String: String]) -> [RadialDirection: String] {
        var result: [RadialDirection: String] = [:]
        for (key, value) in map {
            guard let raw = Int(key), let direction = RadialDirection(rawValue: raw) else { continue }
            result[direction] = value
        }
        return result
    }

    private static func radialIconsFromMap(_ map: [String: String]) -> [RadialDirection: String] {
        var result: [RadialDirection: String] = [:]
        for (key, value) in map {
            guard let raw = Int(key), let direction = RadialDirection(rawValue: raw) else { continue }
            result[direction] = value
        }
        return result
    }

    private static func radialColorsFromMap(_ map: [String: String]) -> [RadialDirection: NSColor] {
        var result: [RadialDirection: NSColor] = [:]
        for (key, value) in map {
            guard let raw = Int(key), let direction = RadialDirection(rawValue: raw), let color = NSColor(hex: value) else { continue }
            result[direction] = color
        }
        return result
    }

    private static func radialImagesFromMap(_ map: [String: String]) -> [RadialDirection: String] {
        var result: [RadialDirection: String] = [:]
        for (key, value) in map {
            guard let raw = Int(key), let direction = RadialDirection(rawValue: raw) else { continue }
            result[direction] = value
        }
        return result
    }

    private static func parseHotCommands(_ payload: Any?) throws -> [HotCommandItem] {
        guard let items = payload as? [[String: Any]] else { return [] }
        var result: [HotCommandItem] = []
        for item in items {
            let label = item["label"] as? String ?? ""
            let actionValue = item["action"] as? String ?? ""
            guard let action = MappingAction.fromStorage(actionValue) else { continue }
            result.append(HotCommandItem(label: label, action: action))
        }
        return result
    }

    private static func notifyConfigUpdated() {
        DistributedNotificationCenter.default().post(name: notificationName, object: nil, userInfo: nil)
    }

    private static func parseControlInput(_ raw: String) -> ControlInput? {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: " ", with: "")
            .lowercased()
        if let input = ControlInput(rawValue: normalized) {
            return input
        }
        switch normalized {
        case "dpadup": return .dpadUp
        case "dpaddown": return .dpadDown
        case "dpadleft": return .dpadLeft
        case "dpadright": return .dpadRight
        case "leftsticky": return .leftStickY
        case "rightsticky": return .rightStickY
        default: return nil
        }
    }

    private static func parseDirection(_ raw: String) -> RadialDirection? {
        if let value = Int(raw), let direction = RadialDirection(rawValue: value) { return direction }
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: " ", with: "")
            .lowercased()
        switch normalized {
        case "east": return .east
        case "northeast": return .northEast
        case "north": return .north
        case "northwest": return .northWest
        case "west": return .west
        case "southwest": return .southWest
        case "south": return .south
        case "southeast": return .southEast
        default: return nil
        }
    }

    private static func extractOption(_ name: String, from args: inout [String]) -> String? {
        guard let index = args.firstIndex(of: name) else { return nil }
        guard index + 1 < args.count else { return nil }
        let value = args[index + 1]
        args.remove(at: index + 1)
        args.remove(at: index)
        return value
    }

    private static func readData(from path: String) throws -> Data {
        if path == "-" {
            return FileHandle.standardInput.readDataToEndOfFile()
        }
        return try Data(contentsOf: URL(fileURLWithPath: path))
    }

    private static func write(data: Data, to path: String) throws {
        let url = URL(fileURLWithPath: path)
        try data.write(to: url, options: [.atomic])
    }

    private static func printUsage() {
        let usage = """
        Usage:
          controller-mapper config show [--domain <bundleId>]
          controller-mapper config export <path> [--domain <bundleId>]
          controller-mapper config apply <path|-> [--domain <bundleId>] [--no-notify]
          controller-mapper config set mapping <input> <action> [--domain <bundleId>] [--no-notify]
          controller-mapper config set radial <action|label|icon|color|image> <direction> <value> [--domain <bundleId>] [--no-notify]
          controller-mapper config set hot-commands <path|-> [--domain <bundleId>] [--no-notify]
          controller-mapper config reset <mappings|radial|hot-commands|all> [--domain <bundleId>] [--no-notify]
          controller-mapper config profile <name> [--domain <bundleId>] [--no-notify]
          controller-mapper config profiles
          controller-mapper config notify

        Notes:
          - Actions use storage tokens (e.g. "spaceLeft", "radialMenu", "combo:C-M:Tab", "command:BASE64", "text:BASE64").
          - Directions accept 0-7 or names like northEast/south-west.
          - Inputs accept raw names like l2, r2, dpadUp, dpadLeft, leftStickY, rightStickY.
        """
        print(usage)
    }

    private struct CLIError: LocalizedError, CustomStringConvertible {
        let message: String
        init(_ message: String) { self.message = message }
        var errorDescription: String? { message }
        var description: String { message }
    }
}
