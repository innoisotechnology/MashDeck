using System.Runtime.InteropServices;
using System.Text;

namespace MashDeck.Windows.Services;

/// <summary>
/// Service for window management operations (cycling windows, virtual desktops).
/// </summary>
public class WindowService
{
    // Window enumeration
    private delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")]
    private static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

    [DllImport("user32.dll")]
    private static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern int GetWindowTextLength(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

    [DllImport("user32.dll")]
    private static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    private static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    private static extern IntPtr GetWindow(IntPtr hWnd, uint uCmd);

    [DllImport("user32.dll")]
    private static extern bool IsIconic(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

    [DllImport("user32.dll")]
    private static extern IntPtr GetShellWindow();

    [DllImport("dwmapi.dll")]
    private static extern int DwmGetWindowAttribute(IntPtr hwnd, int dwAttribute, out bool pvAttribute, int cbAttribute);

    private const int GW_OWNER = 4;
    private const int SW_RESTORE = 9;
    private const int DWMWA_CLOAKED = 14;

    private readonly KeyboardService _keyboardService;
    private readonly List<IntPtr> _windowList = new();
    private int _currentIndex = 0;

    public WindowService(KeyboardService keyboardService)
    {
        _keyboardService = keyboardService;
    }

    /// <summary>
    /// Cycle to the next window in the current virtual desktop.
    /// </summary>
    public void CycleWindows()
    {
        RefreshWindowList();

        if (_windowList.Count == 0)
        {
            AppLog.Debug("No windows to cycle");
            return;
        }

        var foreground = GetForegroundWindow();
        var currentIndex = _windowList.IndexOf(foreground);

        // Move to next window
        var nextIndex = (currentIndex + 1) % _windowList.Count;
        var nextWindow = _windowList[nextIndex];

        FocusWindow(nextWindow);
    }

    /// <summary>
    /// Switch to the left virtual desktop.
    /// Uses Win+Ctrl+Left keyboard shortcut.
    /// </summary>
    public void SwitchDesktopLeft()
    {
        _keyboardService.SendCombo(new Models.KeyCombo("Left", Models.KeyModifier.Win | Models.KeyModifier.Control));
        AppLog.Debug("Switched to left desktop");
    }

    /// <summary>
    /// Switch to the right virtual desktop.
    /// Uses Win+Ctrl+Right keyboard shortcut.
    /// </summary>
    public void SwitchDesktopRight()
    {
        _keyboardService.SendCombo(new Models.KeyCombo("Right", Models.KeyModifier.Win | Models.KeyModifier.Control));
        AppLog.Debug("Switched to right desktop");
    }

    private void RefreshWindowList()
    {
        _windowList.Clear();
        var shellWindow = GetShellWindow();

        EnumWindows((hWnd, lParam) =>
        {
            // Skip invisible windows
            if (!IsWindowVisible(hWnd))
                return true;

            // Skip shell window (desktop)
            if (hWnd == shellWindow)
                return true;

            // Skip windows with no title
            var titleLength = GetWindowTextLength(hWnd);
            if (titleLength == 0)
                return true;

            // Skip owned windows (child windows)
            if (GetWindow(hWnd, GW_OWNER) != IntPtr.Zero)
                return true;

            // Skip cloaked windows (hidden by DWM, e.g., other virtual desktops)
            if (DwmGetWindowAttribute(hWnd, DWMWA_CLOAKED, out bool isCloaked, sizeof(int)) == 0 && isCloaked)
                return true;

            _windowList.Add(hWnd);
            return true;
        }, IntPtr.Zero);

        AppLog.Debug($"Found {_windowList.Count} windows");
    }

    private void FocusWindow(IntPtr hWnd)
    {
        // Restore if minimized
        if (IsIconic(hWnd))
            ShowWindow(hWnd, SW_RESTORE);

        SetForegroundWindow(hWnd);

        var sb = new StringBuilder(256);
        GetWindowText(hWnd, sb, sb.Capacity);
        AppLog.Debug($"Focused: {sb}");
    }
}
