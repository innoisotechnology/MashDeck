using System.Drawing;
using System.Windows;
using System.Windows.Controls;
using Hardcodet.Wpf.TaskbarNotification;
using MashDeck.Windows.Services;

namespace MashDeck.Windows.Views;

/// <summary>
/// System tray icon and context menu.
/// </summary>
public class TrayIcon : IDisposable
{
    private readonly TaskbarIcon _taskbarIcon;
    private readonly App _app;
    private readonly MappingStore _mappingStore;
    private readonly ControllerService _controllerService;

    private MenuItem? _statusMenuItem;
    private MenuItem? _controllerMenuItem;
    private MenuItem? _toggleMenuItem;

    public TrayIcon(App app, MappingStore mappingStore, ControllerService controllerService)
    {
        _app = app;
        _mappingStore = mappingStore;
        _controllerService = controllerService;

        _taskbarIcon = new TaskbarIcon
        {
            ToolTipText = "MashDeck",
            ContextMenu = CreateContextMenu()
        };

        // Set icon
        try
        {
            _taskbarIcon.Icon = CreateDefaultIcon();
        }
        catch
        {
            // Use a simple fallback if icon loading fails
            _taskbarIcon.Icon = SystemIcons.Application;
        }

        UpdateStatus(true);
        UpdateControllerStatus(_controllerService.IsConnected);
    }

    public void UpdateStatus(bool enabled)
    {
        if (_statusMenuItem != null)
            _statusMenuItem.Header = enabled ? "Status: On" : "Status: Off";

        if (_toggleMenuItem != null)
            _toggleMenuItem.Header = enabled ? "Disable" : "Enable";

        _taskbarIcon.ToolTipText = enabled ? "MashDeck - Active" : "MashDeck - Disabled";
    }

    public void UpdateControllerStatus(bool connected)
    {
        if (_controllerMenuItem != null)
        {
            _controllerMenuItem.Header = connected
                ? $"Controller: {_controllerService.ControllerName}"
                : "Controller: Not connected";
        }
    }

    private ContextMenu CreateContextMenu()
    {
        var menu = new ContextMenu();

        // Status
        _statusMenuItem = new MenuItem { Header = "Status: On", IsEnabled = false };
        menu.Items.Add(_statusMenuItem);

        // Controller
        _controllerMenuItem = new MenuItem { Header = "Controller: Not connected", IsEnabled = false };
        menu.Items.Add(_controllerMenuItem);

        menu.Items.Add(new Separator());

        // Toggle
        _toggleMenuItem = new MenuItem { Header = "Disable" };
        _toggleMenuItem.Click += (s, e) => _app.IsEnabled = !_app.IsEnabled;
        menu.Items.Add(_toggleMenuItem);

        menu.Items.Add(new Separator());

        // Configure Mappings
        var mappingsItem = new MenuItem { Header = "Configure Mappings..." };
        mappingsItem.Click += (s, e) => _app.ShowMappingsWindow();
        menu.Items.Add(mappingsItem);

        // View Logs
        var logsItem = new MenuItem { Header = "View Logs..." };
        logsItem.Click += (s, e) => _app.ShowLogWindow();
        menu.Items.Add(logsItem);

        menu.Items.Add(new Separator());

        // Mappings submenu
        var mappingsSubmenu = new MenuItem { Header = "Current Mappings" };
        RefreshMappingsSubmenu(mappingsSubmenu);
        _mappingStore.OnChange += () => Application.Current.Dispatcher.Invoke(() => RefreshMappingsSubmenu(mappingsSubmenu));
        menu.Items.Add(mappingsSubmenu);

        menu.Items.Add(new Separator());

        // Exit
        var exitItem = new MenuItem { Header = "Exit" };
        exitItem.Click += (s, e) => _app.ExitApp();
        menu.Items.Add(exitItem);

        return menu;
    }

    private void RefreshMappingsSubmenu(MenuItem submenu)
    {
        submenu.Items.Clear();

        foreach (var summary in _mappingStore.GetMappingSummary())
        {
            var item = new MenuItem { Header = summary, IsEnabled = false };
            submenu.Items.Add(item);
        }

        if (submenu.Items.Count == 0)
        {
            var item = new MenuItem { Header = "(No mappings)", IsEnabled = false };
            submenu.Items.Add(item);
        }
    }

    private static Icon CreateDefaultIcon()
    {
        // Create a simple 16x16 icon programmatically
        using var bmp = new Bitmap(16, 16);
        using var g = Graphics.FromImage(bmp);

        // Draw a simple gamepad-like icon
        g.Clear(Color.Transparent);
        using var brush = new SolidBrush(Color.FromArgb(64, 156, 255)); // Blue
        g.FillEllipse(brush, 2, 4, 12, 8);

        // Add button dots
        using var whiteBrush = new SolidBrush(Color.White);
        g.FillEllipse(whiteBrush, 9, 6, 3, 3);
        g.FillEllipse(whiteBrush, 5, 6, 3, 3);

        var iconHandle = bmp.GetHicon();
        return Icon.FromHandle(iconHandle);
    }

    public void Dispose()
    {
        _taskbarIcon.Dispose();
    }
}
