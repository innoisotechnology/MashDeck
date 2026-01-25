import Foundation
import AppKit

enum UpdateCLI {
    static func runIfRequested() -> Bool {
        let args = CommandLine.arguments
        guard args.count >= 2, args[1] == "update" else { return false }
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
        if args.contains("--help") || args.contains("-h") {
            printUsage()
            return
        }

        let repo = extractOption("--repo", from: &args) ?? "innoisotechnology/MashDeck"
        let pattern = extractOption("--pattern", from: &args) ?? "MashDeck-*.zip"
        let installDir = extractOption("--install-dir", from: &args) ?? "/Applications"
        let skipInstall = args.contains("--no-install")
        let skipQuit = args.contains("--no-quit")

        let tmpRoot = FileManager.default.temporaryDirectory.appendingPathComponent("mashdeck-update-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmpRoot, withIntermediateDirectories: true)

        let downloadOk = runProcess(
            path: "/usr/bin/env",
            arguments: [
                "gh",
                "release",
                "download",
                "--repo",
                repo,
                "--pattern",
                pattern,
                "--dir",
                tmpRoot.path,
                "--clobber"
            ]
        )
        guard downloadOk else {
            throw CLIError("Failed to download release asset via gh. Ensure gh is installed and authenticated.")
        }

        guard let zipPath = newestZip(in: tmpRoot) else {
            throw CLIError("No zip matching \(pattern) found in \(tmpRoot.path)")
        }

        let unpackDir = tmpRoot.appendingPathComponent("unpacked")
        try FileManager.default.createDirectory(at: unpackDir, withIntermediateDirectories: true)
        let unzipOk = runProcess(path: "/usr/bin/ditto", arguments: ["-x", "-k", zipPath.path, unpackDir.path])
        guard unzipOk else {
            throw CLIError("Failed to unzip \(zipPath.path)")
        }

        guard let appPath = findApp(in: unpackDir) else {
            throw CLIError("MashDeck.app not found in release archive")
        }

        if skipInstall {
            print("Downloaded to \(zipPath.path)")
            print("Unpacked app at \(appPath.path)")
            return
        }

        if !skipQuit {
            try terminateRunningApp(bundleId: "com.innoiso.mashdeck", timeoutSeconds: 10)
        }

        let targetDir = URL(fileURLWithPath: installDir, isDirectory: true)
        let targetApp = targetDir.appendingPathComponent("MashDeck.app")

        if FileManager.default.fileExists(atPath: targetApp.path) {
            try FileManager.default.removeItem(at: targetApp)
        }

        let copyOk = runProcess(path: "/usr/bin/ditto", arguments: [appPath.path, targetApp.path])
        guard copyOk else {
            throw CLIError("Failed to install app to \(targetApp.path)")
        }

        print("Installed \(targetApp.path)")
    }

    private static func newestZip(in directory: URL) -> URL? {
        guard let contents = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) else {
            return nil
        }
        let zips = contents.filter { $0.pathExtension.lowercased() == "zip" }
        return zips.max { lhs, rhs in
            let lhsDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let rhsDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return lhsDate < rhsDate
        }
    }

    private static func findApp(in directory: URL) -> URL? {
        let enumerator = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: nil)
        while let url = enumerator?.nextObject() as? URL {
            if url.pathExtension == "app" {
                return url
            }
        }
        return nil
    }

    private static func terminateRunningApp(bundleId: String, timeoutSeconds: TimeInterval) throws {
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: bundleId)
        guard !apps.isEmpty else { return }
        for app in apps {
            app.terminate()
        }
        let deadline = Date().addingTimeInterval(timeoutSeconds)
        while Date() < deadline {
            if NSRunningApplication.runningApplications(withBundleIdentifier: bundleId).isEmpty {
                return
            }
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.2))
        }
        throw CLIError("MashDeck is still running. Quit it and retry or use --no-quit.")
    }

    private static func runProcess(path: String, arguments: [String]) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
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
        let usage = """
        Usage:
          controller-mapper update [--repo <owner/name>] [--pattern <asset-glob>]
                                  [--install-dir <path>] [--no-install] [--no-quit]

        Defaults:
          --repo innoisotechnology/MashDeck
          --pattern MashDeck-*.zip
          --install-dir /Applications

        Notes:
          - Uses the GitHub CLI (gh) to download the latest release asset.
          - Requires a release asset zip containing MashDeck.app.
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
