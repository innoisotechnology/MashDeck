import Foundation

enum RemoveHotCommandCLI {
    static func runIfRequested() -> Bool {
        let args = CommandLine.arguments
        guard args.count >= 2, args[1] == "remove-hot-command" else { return false }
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
        let labelFilter = extractOption("--label", from: &args)
        let actionToken = extractOption("--action", from: &args)
        let commandText = extractOption("--command", from: &args)
        if args.contains("--no-notify") {
            shouldNotify = false
            args.removeAll { $0 == "--no-notify" }
        }

        if labelFilter == nil, actionToken == nil, commandText == nil {
            throw CLIUserDefaultsError("remove-hot-command requires --label, --action, or --command")
        }

        let actionFilter: MappingAction?
        if let commandText {
            actionFilter = .command(commandText)
        } else if let actionToken {
            actionFilter = MappingAction.fromStorage(actionToken)
        } else {
            actionFilter = nil
        }

        let defaults = try CLIUserDefaults.open(domain: domain)
        let store = HotCommandStore(defaults: defaults)
        let items = store.items()

        let filtered = items.filter { item in
            if let labelFilter, item.label != labelFilter { return true }
            if let actionFilter, item.action != actionFilter { return true }
            return false
        }

        if filtered.count != items.count {
            store.setItems(filtered)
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
              controller-mapper remove-hot-command --label <label> [--domain <bundleId>] [--no-notify]
              controller-mapper remove-hot-command --command <command...> [--domain <bundleId>] [--no-notify]
              controller-mapper remove-hot-command --action <storage-token> [--domain <bundleId>] [--no-notify]

            Examples:
              controller-mapper remove-hot-command --label "Complete Session"
              controller-mapper remove-hot-command --command "session-harbor session-complete"
              controller-mapper remove-hot-command --action "combo:C:C"
            """
        )
    }
}
