import AppKit

final class AppLog {
    static let shared = AppLog()

    enum Level: String {
        case info = "INFO"
        case debug = "DEBUG"
        case warning = "WARN"
        case error = "ERROR"
    }

    struct Entry {
        let timestamp: Date
        let level: Level
        let message: String
    }

    private let maxEntries = 2000
    private var entries: [Entry] = []
    private var observers: [UUID: (Entry) -> Void] = [:]
    private let formatter: DateFormatter

    private init() {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        self.formatter = formatter
    }

    @discardableResult
    func log(_ message: String, level: Level = .info, alsoPrint: Bool = true) -> Entry {
        let entry = Entry(timestamp: Date(), level: level, message: message)
        entries.append(entry)
        if entries.count > maxEntries {
            entries.removeFirst(entries.count - maxEntries)
        }
        observers.values.forEach { handler in
            handler(entry)
        }
        if alsoPrint {
            Swift.print(format(entry))
        }
        return entry
    }

    func snapshot() -> [Entry] {
        return entries
    }

    func addObserver(_ handler: @escaping (Entry) -> Void) -> UUID {
        let id = UUID()
        observers[id] = handler
        return id
    }

    func removeObserver(_ id: UUID) {
        observers.removeValue(forKey: id)
    }

    func format(_ entry: Entry) -> String {
        return "\(formatter.string(from: entry.timestamp)) [\(entry.level.rawValue)] \(entry.message)"
    }
}
