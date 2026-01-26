import Foundation

enum AddHotCommandCLI {
    static func runIfRequested() -> Bool {
        let args = CommandLine.arguments
        guard args.count >= 2, args[1] == "add-hot-command" else { return false }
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
        if rawArgs.contains("-h") || rawArgs.contains("--help") {
            printUsage()
            return
        }

        var args = rawArgs
        var shouldNotify = true
        let domain = extractOption("--domain", from: &args) ?? "com.innoiso.mashdeck"
        let comboToken = extractOption("--combo", from: &args)
        let textValue = extractOption("--text", from: &args)
        if args.contains("--no-notify") {
            shouldNotify = false
            args.removeAll { $0 == "--no-notify" }
        }

        let label: String
        let action: MappingAction
        if let comboToken {
            guard !args.isEmpty else {
                throw CLIUserDefaultsError("add-hot-command requires <label> when using --combo")
            }
            label = args.joined(separator: " ")
            let normalized = comboToken
                .replacingOccurrences(of: "+", with: "-")
                .replacingOccurrences(of: "ctrl", with: "C")
                .replacingOccurrences(of: "control", with: "C")
                .replacingOccurrences(of: "cmd", with: "M")
                .replacingOccurrences(of: "command", with: "M")
                .replacingOccurrences(of: "opt", with: "O")
                .replacingOccurrences(of: "option", with: "O")
                .replacingOccurrences(of: "shift", with: "S")
            guard let combo = KeyCombo.fromCompactToken(normalized) else {
                throw CLIUserDefaultsError("Invalid combo token: \(comboToken)")
            }
            action = .combo(combo)
        } else if let textValue {
            guard !args.isEmpty else {
                throw CLIUserDefaultsError("add-hot-command requires <label> when using --text")
            }
            label = args.joined(separator: " ")
            action = .insertText(textValue)
        } else {
            guard args.count >= 2 else {
                throw CLIUserDefaultsError("add-hot-command requires <label> <command>")
            }
            label = args[0]
            let command = args.dropFirst().joined(separator: " ")
            action = .command(command)
        }

        let defaults = try CLIUserDefaults.open(domain: domain)
        let store = HotCommandStore(defaults: defaults)
        var items = store.items()
        let newItem = HotCommandItem(label: label, action: action)

        if !items.contains(newItem) {
            items.append(newItem)
            store.setItems(items)
            defaults.synchronize()
            if shouldNotify {
                DistributedNotificationCenter.default().post(
                    name: ConfigCLI.notificationName,
                    object: nil,
                    userInfo: nil
                )
            }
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

    private static func printUsage() {
        print(
            """
            Usage:
              controller-mapper add-hot-command <label> <command...> [--domain <bundleId>] [--no-notify]
              controller-mapper add-hot-command <label> --combo <token> [--domain <bundleId>] [--no-notify]
              controller-mapper add-hot-command <label> --text <text> [--domain <bundleId>] [--no-notify]

            Examples:
              controller-mapper add-hot-command "Complete Session" session-harbor session-complete
              controller-mapper add-hot-command "Complete Session" "session-harbor session-complete"
              controller-mapper add-hot-command "Terminal Interrupt" --combo C:C
              controller-mapper add-hot-command "Terminal Interrupt" --combo Control+C
              controller-mapper add-hot-command "Complete Session" --text "session-harbor session-complete"
            """
        )
    }
}
