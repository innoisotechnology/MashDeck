using System.Collections.ObjectModel;
using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Data;
using System.Windows.Media;
using MashDeck.Windows.Services;

namespace MashDeck.Windows.Views;

/// <summary>
/// Converter for log level to color.
/// </summary>
public class LogLevelColorConverter : IValueConverter
{
    public object Convert(object value, Type targetType, object parameter, CultureInfo culture)
    {
        if (value is LogLevel level)
        {
            return level switch
            {
                LogLevel.Debug => new SolidColorBrush(Color.FromRgb(128, 128, 128)),
                LogLevel.Info => new SolidColorBrush(Color.FromRgb(64, 156, 255)),
                LogLevel.Warn => new SolidColorBrush(Color.FromRgb(255, 200, 64)),
                LogLevel.Error => new SolidColorBrush(Color.FromRgb(255, 80, 80)),
                _ => new SolidColorBrush(Colors.White)
            };
        }
        return new SolidColorBrush(Colors.White);
    }

    public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture)
    {
        throw new NotImplementedException();
    }
}

/// <summary>
/// Window for viewing application logs.
/// </summary>
public partial class LogWindow : Window
{
    private readonly ObservableCollection<LogEntry> _filteredEntries = new();
    private LogLevel _minLevel = LogLevel.Debug;

    public LogWindow()
    {
        // Add converter to resources before InitializeComponent
        Resources.Add("LogLevelColorConverter", new LogLevelColorConverter());

        InitializeComponent();

        LogList.ItemsSource = _filteredEntries;

        // Subscribe to new log entries
        AppLog.OnLog += OnNewLogEntry;

        // Load existing entries
        RefreshList();

        Closed += (s, e) => AppLog.OnLog -= OnNewLogEntry;
    }

    private void OnNewLogEntry(LogEntry entry)
    {
        Dispatcher.Invoke(() =>
        {
            if (entry.Level >= _minLevel)
            {
                _filteredEntries.Add(entry);

                // Auto-scroll to bottom
                if (_filteredEntries.Count > 0)
                    LogList.ScrollIntoView(_filteredEntries[^1]);
            }
        });
    }

    private void RefreshList()
    {
        _filteredEntries.Clear();
        foreach (var entry in AppLog.Entries.Where(e => e.Level >= _minLevel))
        {
            _filteredEntries.Add(entry);
        }
    }

    private void LevelFilter_Changed(object sender, SelectionChangedEventArgs e)
    {
        if (LevelFilter.SelectedIndex == 0)
            _minLevel = LogLevel.Debug;
        else if (LevelFilter.SelectedIndex == 1)
            _minLevel = LogLevel.Info;
        else if (LevelFilter.SelectedIndex == 2)
            _minLevel = LogLevel.Warn;
        else
            _minLevel = LogLevel.Error;

        RefreshList();
    }

    private void Clear_Click(object sender, RoutedEventArgs e)
    {
        AppLog.Clear();
        _filteredEntries.Clear();
    }

    private void Close_Click(object sender, RoutedEventArgs e)
    {
        Close();
    }
}
