namespace MashDeck.Windows.Services;

/// <summary>
/// Log entry with timestamp and level.
/// </summary>
public record LogEntry(DateTime Timestamp, LogLevel Level, string Message);

/// <summary>
/// Log levels.
/// </summary>
public enum LogLevel
{
    Debug,
    Info,
    Warn,
    Error
}

/// <summary>
/// Simple in-memory logging service with observer support.
/// </summary>
public static class AppLog
{
    private const int MaxEntries = 2000;
    private static readonly List<LogEntry> _entries = new();
    private static readonly object _lock = new();

    public static event Action<LogEntry>? OnLog;

    public static IReadOnlyList<LogEntry> Entries
    {
        get
        {
            lock (_lock)
                return _entries.ToList();
        }
    }

    public static void Debug(string message) => Log(LogLevel.Debug, message);
    public static void Info(string message) => Log(LogLevel.Info, message);
    public static void Warn(string message) => Log(LogLevel.Warn, message);
    public static void Error(string message) => Log(LogLevel.Error, message);

    private static void Log(LogLevel level, string message)
    {
        var entry = new LogEntry(DateTime.Now, level, message);

        lock (_lock)
        {
            _entries.Add(entry);
            if (_entries.Count > MaxEntries)
                _entries.RemoveAt(0);
        }

        OnLog?.Invoke(entry);

#if DEBUG
        System.Diagnostics.Debug.WriteLine($"[{level}] {message}");
#endif
    }

    public static void Clear()
    {
        lock (_lock)
            _entries.Clear();
    }
}
