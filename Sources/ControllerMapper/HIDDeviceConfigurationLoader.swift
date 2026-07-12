import Foundation

struct HIDDeviceConfigurationLoadResult {
    let directoryURL: URL
    let configurations: [HIDDeviceConfiguration]
    let errors: [String]
}

enum HIDDeviceConfigurationLoader {
    static var defaultDirectoryURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/MashDeck/HID Devices", isDirectory: true)
    }

    static func load(
        directoryURL: URL = defaultDirectoryURL,
        fileManager: FileManager = .default
    ) -> HIDDeviceConfigurationLoadResult {
        var errors: [String] = []
        do {
            try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        } catch {
            return HIDDeviceConfigurationLoadResult(
                directoryURL: directoryURL,
                configurations: [],
                errors: ["Could not create HID configuration directory: \(error.localizedDescription)"]
            )
        }

        let urls: [URL]
        do {
            urls = try fileManager.contentsOfDirectory(
                at: directoryURL,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            )
            .filter { $0.pathExtension.lowercased() == "json" }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        } catch {
            return HIDDeviceConfigurationLoadResult(
                directoryURL: directoryURL,
                configurations: [],
                errors: ["Could not list HID configurations: \(error.localizedDescription)"]
            )
        }

        let decoder = JSONDecoder()
        var configurations: [HIDDeviceConfiguration] = []
        var matchedDeviceIDs: Set<String> = []
        for url in urls {
            do {
                let data = try Data(contentsOf: url)
                let configuration = try decoder.decode(HIDDeviceConfiguration.self, from: data)
                try validate(configuration)
                let deviceID = "\(configuration.vendorID):\(configuration.productID)"
                guard matchedDeviceIDs.insert(deviceID).inserted else {
                    throw HIDDeviceConfigurationError(
                        "another file already configures VID \(configuration.vendorID) / PID \(configuration.productID)"
                    )
                }
                configurations.append(configuration)
            } catch {
                errors.append("\(url.lastPathComponent): \(error.localizedDescription)")
            }
        }

        return HIDDeviceConfigurationLoadResult(
            directoryURL: directoryURL,
            configurations: configurations,
            errors: errors
        )
    }

    private static func validate(_ configuration: HIDDeviceConfiguration) throws {
        guard !configuration.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw HIDDeviceConfigurationError("name cannot be empty")
        }
        guard configuration.vendorID > 0, configuration.productID > 0 else {
            throw HIDDeviceConfigurationError("vendorID and productID must be positive integers")
        }
        guard (1...4096).contains(configuration.maximumReportLength) else {
            throw HIDDeviceConfigurationError("maximumReportLength must be between 1 and 4096")
        }
        guard !configuration.bindings.isEmpty else {
            throw HIDDeviceConfigurationError("bindings cannot be empty")
        }

        var bindingIDs: Set<String> = []
        for binding in configuration.bindings {
            guard binding.byteIndex >= 0, binding.byteIndex < configuration.maximumReportLength else {
                throw HIDDeviceConfigurationError(
                    "\(binding.label): byteIndex must fit inside maximumReportLength"
                )
            }
            guard binding.mask != 0 else {
                throw HIDDeviceConfigurationError("\(binding.label): mask cannot be zero")
            }
            guard binding.input != nil || binding.suppression != nil else {
                throw HIDDeviceConfigurationError(
                    "\(binding.label): binding needs an input, suppression, or both"
                )
            }
            let bindingID = "\(binding.reportID):\(binding.byteIndex):\(binding.mask)"
            guard bindingIDs.insert(bindingID).inserted else {
                throw HIDDeviceConfigurationError("\(binding.label): duplicate report/byte/mask binding")
            }
        }
    }
}

private struct HIDDeviceConfigurationError: LocalizedError {
    let message: String

    init(_ message: String) {
        self.message = message
    }

    var errorDescription: String? { message }
}
