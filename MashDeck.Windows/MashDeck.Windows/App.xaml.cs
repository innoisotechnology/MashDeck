using System.Windows;
using MashDeck.Windows.Models;
using MashDeck.Windows.Services;
using MashDeck.Windows.Views;

namespace MashDeck.Windows;

/// <summary>
/// Main application class for MashDeck Windows.
/// </summary>
public partial class App : Application
{
    private TrayIcon? _trayIcon;
    private ControllerService? _controllerService;
    private KeyboardService? _keyboardService;
    private MappingStore? _mappingStore;
    private WindowService? _windowService;
    private RadialMenuWindow? _radialMenuWindow;

    private bool _isEnabled = true;
    private bool _radialMenuVisible = false;

    public bool IsEnabled
    {
        get => _isEnabled;
        set
        {
            _isEnabled = value;
            _trayIcon?.UpdateStatus(value);
            AppLog.Info($"Mapper {(value ? "enabled" : "disabled")}");
        }
    }

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);

        // Initialize services
        _keyboardService = new KeyboardService();
        _mappingStore = new MappingStore();
        _windowService = new WindowService(_keyboardService);
        _controllerService = new ControllerService();

        // Set up controller event handlers
        _controllerService.InputPressed += OnControllerInputPressed;
        _controllerService.InputReleased += OnControllerInputReleased;
        _controllerService.AnalogInput += OnControllerAnalogInput;
        _controllerService.ConnectionChanged += OnControllerConnectionChanged;

        // Create system tray icon
        _trayIcon = new TrayIcon(this, _mappingStore, _controllerService);

        // Create radial menu window (hidden)
        _radialMenuWindow = new RadialMenuWindow(_mappingStore);

        // Start controller polling
        _controllerService.Start();

        AppLog.Info("MashDeck started");
    }

    protected override void OnExit(ExitEventArgs e)
    {
        _controllerService?.Dispose();
        _trayIcon?.Dispose();
        _radialMenuWindow?.Close();
        base.OnExit(e);
    }

    private void OnControllerInputPressed(object? sender, ControllerInputEventArgs e)
    {
        if (!_isEnabled && e.Input != ControlInput.L3 && e.Input != ControlInput.R3)
            return;

        // Handle radial menu interactions
        if (_radialMenuVisible)
        {
            switch (e.Input)
            {
                case ControlInput.A:
                    ConfirmRadialSelection();
                    return;
                case ControlInput.B:
                    HideRadialMenu();
                    return;
            }
        }

        var action = _mappingStore!.GetAction(e.Input);
        PerformAction(action, e.Input.Label());
    }

    private void OnControllerInputReleased(object? sender, ControllerInputEventArgs e)
    {
        // Handle release events if needed
    }

    private void OnControllerAnalogInput(object? sender, ControllerInputEventArgs e)
    {
        if (!_isEnabled) return;

        if (e.Input == ControlInput.RightStickY)
        {
            var action = _mappingStore!.GetAction(ControlInput.RightStickY);
            if (action.Type == MappingActionType.ScrollY)
            {
                // Convert analog value to scroll amount
                var scrollAmount = (int)(e.AnalogValue * 3);
                if (scrollAmount != 0)
                    _keyboardService!.SendScroll(scrollAmount);
            }
        }

        // Update radial menu direction from left stick
        if (_radialMenuVisible)
        {
            var (x, y) = _controllerService!.GetLeftStick();
            _radialMenuWindow?.UpdateDirection(x, y);
        }
    }

    private void OnControllerConnectionChanged(object? sender, bool connected)
    {
        _trayIcon?.UpdateControllerStatus(connected);
    }

    private void PerformAction(MappingAction action, string inputLabel)
    {
        AppLog.Debug($"{inputLabel} → {action.Label}");

        switch (action.Type)
        {
            case MappingActionType.None:
                break;

            case MappingActionType.Combo:
                if (action.Combo != null)
                    _keyboardService!.SendCombo(action.Combo);
                break;

            case MappingActionType.DesktopLeft:
                _windowService!.SwitchDesktopLeft();
                break;

            case MappingActionType.DesktopRight:
                _windowService!.SwitchDesktopRight();
                break;

            case MappingActionType.WindowCycle:
                _windowService!.CycleWindows();
                break;

            case MappingActionType.ToggleEnabled:
                IsEnabled = !IsEnabled;
                break;

            case MappingActionType.RadialMenu:
                ToggleRadialMenu();
                break;

            case MappingActionType.Command:
                if (!string.IsNullOrEmpty(action.CommandText))
                    ExecuteCommand(action.CommandText);
                break;

            case MappingActionType.ScrollY:
                // Handled in AnalogInput
                break;
        }
    }

    private void ToggleRadialMenu()
    {
        if (_radialMenuVisible)
            HideRadialMenu();
        else
            ShowRadialMenu();
    }

    private void ShowRadialMenu()
    {
        _radialMenuVisible = true;
        _radialMenuWindow?.Show();
        AppLog.Debug("Radial menu shown");
    }

    private void HideRadialMenu()
    {
        _radialMenuVisible = false;
        _radialMenuWindow?.Hide();
        AppLog.Debug("Radial menu hidden");
    }

    private void ConfirmRadialSelection()
    {
        var selectedAction = _radialMenuWindow?.GetSelectedAction();
        HideRadialMenu();

        if (selectedAction != null && selectedAction.Type != MappingActionType.None)
        {
            PerformAction(selectedAction, "Radial Menu");
        }
    }

    private void ExecuteCommand(string command)
    {
        try
        {
            var psi = new System.Diagnostics.ProcessStartInfo
            {
                FileName = "cmd.exe",
                Arguments = $"/c {command}",
                UseShellExecute = false,
                CreateNoWindow = true
            };
            System.Diagnostics.Process.Start(psi);
            AppLog.Info($"Executed command: {command}");
        }
        catch (Exception ex)
        {
            AppLog.Error($"Failed to execute command: {ex.Message}");
        }
    }

    public void ShowMappingsWindow()
    {
        var window = new MappingsWindow(_mappingStore!);
        window.Show();
    }

    public void ShowLogWindow()
    {
        var window = new LogWindow();
        window.Show();
    }

    public void ExitApp()
    {
        Shutdown();
    }
}
