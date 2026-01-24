using System.Runtime.InteropServices;
using MashDeck.Windows.Models;

namespace MashDeck.Windows.Services;

/// <summary>
/// XInput state structure for controller data.
/// </summary>
[StructLayout(LayoutKind.Sequential)]
public struct XInputGamepad
{
    public ushort Buttons;
    public byte LeftTrigger;
    public byte RightTrigger;
    public short ThumbLX;
    public short ThumbLY;
    public short ThumbRX;
    public short ThumbRY;
}

[StructLayout(LayoutKind.Sequential)]
public struct XInputState
{
    public uint PacketNumber;
    public XInputGamepad Gamepad;
}

/// <summary>
/// XInput button flags.
/// </summary>
[Flags]
public enum XInputButtons : ushort
{
    DpadUp = 0x0001,
    DpadDown = 0x0002,
    DpadLeft = 0x0004,
    DpadRight = 0x0008,
    Start = 0x0010,
    Back = 0x0020,       // Select
    LeftThumb = 0x0040,  // L3
    RightThumb = 0x0080, // R3
    LeftShoulder = 0x0100,  // L1
    RightShoulder = 0x0200, // R1
    A = 0x1000,
    B = 0x2000,
    X = 0x4000,
    Y = 0x8000
}

/// <summary>
/// Event arguments for controller input events.
/// </summary>
public class ControllerInputEventArgs : EventArgs
{
    public ControlInput Input { get; }
    public bool IsPressed { get; }
    public float AnalogValue { get; }

    public ControllerInputEventArgs(ControlInput input, bool isPressed, float analogValue = 0)
    {
        Input = input;
        IsPressed = isPressed;
        AnalogValue = analogValue;
    }
}

/// <summary>
/// Service for handling Xbox/XInput compatible controller input.
/// </summary>
public class ControllerService : IDisposable
{
    // XInput DLL imports
    [DllImport("xinput1_4.dll", EntryPoint = "XInputGetState")]
    private static extern uint XInputGetState(uint dwUserIndex, ref XInputState pState);

    [DllImport("xinput1_4.dll", EntryPoint = "XInputSetState")]
    private static extern uint XInputSetState(uint dwUserIndex, ref XInputVibration pVibration);

    [StructLayout(LayoutKind.Sequential)]
    private struct XInputVibration
    {
        public ushort LeftMotorSpeed;
        public ushort RightMotorSpeed;
    }

    private const uint ERROR_SUCCESS = 0;
    private const uint ERROR_DEVICE_NOT_CONNECTED = 0x048F;

    // Configuration
    private const float TriggerPressThreshold = 0.75f;
    private const float TriggerReleaseThreshold = 0.45f;
    private const float StickDeadzone = 0.2f;
    private const int PollIntervalMs = 16; // ~60Hz

    // State tracking
    private readonly Timer _pollTimer;
    private readonly object _stateLock = new();
    private XInputState _lastState;
    private uint _connectedControllerIndex = uint.MaxValue;
    private bool _isRunning;
    private bool _disposed;

    // Button press state
    private bool _leftTriggerPressed;
    private bool _rightTriggerPressed;
    private bool _aPressed;
    private bool _bPressed;
    private bool _xPressed;
    private bool _yPressed;
    private bool _l1Pressed;
    private bool _r1Pressed;
    private bool _l3Pressed;
    private bool _r3Pressed;
    private bool _startPressed;
    private bool _selectPressed;
    private bool _dpadUpPressed;
    private bool _dpadDownPressed;

    // Events
    public event EventHandler<ControllerInputEventArgs>? InputPressed;
    public event EventHandler<ControllerInputEventArgs>? InputReleased;
    public event EventHandler<ControllerInputEventArgs>? AnalogInput;
    public event EventHandler<bool>? ConnectionChanged;

    public bool IsConnected => _connectedControllerIndex != uint.MaxValue;
    public string ControllerName => IsConnected ? $"Controller {_connectedControllerIndex + 1}" : "No Controller";

    public ControllerService()
    {
        _pollTimer = new Timer(PollController, null, Timeout.Infinite, Timeout.Infinite);
    }

    /// <summary>
    /// Start polling for controller input.
    /// </summary>
    public void Start()
    {
        if (_isRunning) return;
        _isRunning = true;
        _pollTimer.Change(0, PollIntervalMs);
        AppLog.Info("Controller service started");
    }

    /// <summary>
    /// Stop polling for controller input.
    /// </summary>
    public void Stop()
    {
        if (!_isRunning) return;
        _isRunning = false;
        _pollTimer.Change(Timeout.Infinite, Timeout.Infinite);
        AppLog.Info("Controller service stopped");
    }

    /// <summary>
    /// Gets the current state of the left stick.
    /// </summary>
    public (float X, float Y) GetLeftStick()
    {
        lock (_stateLock)
        {
            return NormalizeStick(_lastState.Gamepad.ThumbLX, _lastState.Gamepad.ThumbLY);
        }
    }

    /// <summary>
    /// Gets the current state of the right stick.
    /// </summary>
    public (float X, float Y) GetRightStick()
    {
        lock (_stateLock)
        {
            return NormalizeStick(_lastState.Gamepad.ThumbRX, _lastState.Gamepad.ThumbRY);
        }
    }

    private void PollController(object? state)
    {
        if (!_isRunning) return;

        // Try to find a connected controller
        uint controllerIndex = uint.MaxValue;
        XInputState newState = default;

        for (uint i = 0; i < 4; i++)
        {
            var result = XInputGetState(i, ref newState);
            if (result == ERROR_SUCCESS)
            {
                controllerIndex = i;
                break;
            }
        }

        // Handle connection changes
        var wasConnected = IsConnected;
        if (controllerIndex != _connectedControllerIndex)
        {
            _connectedControllerIndex = controllerIndex;
            if (wasConnected != IsConnected)
            {
                ConnectionChanged?.Invoke(this, IsConnected);
                if (IsConnected)
                    AppLog.Info($"Controller {controllerIndex + 1} connected");
                else
                    AppLog.Info("Controller disconnected");
            }
        }

        if (!IsConnected) return;

        lock (_stateLock)
        {
            // Only process if state changed
            if (newState.PacketNumber == _lastState.PacketNumber)
                return;

            ProcessStateChange(newState);
            _lastState = newState;
        }
    }

    private void ProcessStateChange(XInputState state)
    {
        var buttons = (XInputButtons)state.Gamepad.Buttons;

        // Process digital buttons
        ProcessButton(buttons, XInputButtons.A, ref _aPressed, ControlInput.A);
        ProcessButton(buttons, XInputButtons.B, ref _bPressed, ControlInput.B);
        ProcessButton(buttons, XInputButtons.X, ref _xPressed, ControlInput.X);
        ProcessButton(buttons, XInputButtons.Y, ref _yPressed, ControlInput.Y);
        ProcessButton(buttons, XInputButtons.LeftShoulder, ref _l1Pressed, ControlInput.L1);
        ProcessButton(buttons, XInputButtons.RightShoulder, ref _r1Pressed, ControlInput.R1);
        ProcessButton(buttons, XInputButtons.LeftThumb, ref _l3Pressed, ControlInput.L3);
        ProcessButton(buttons, XInputButtons.RightThumb, ref _r3Pressed, ControlInput.R3);
        ProcessButton(buttons, XInputButtons.Start, ref _startPressed, ControlInput.Start);
        ProcessButton(buttons, XInputButtons.Back, ref _selectPressed, ControlInput.Select);
        ProcessButton(buttons, XInputButtons.DpadUp, ref _dpadUpPressed, ControlInput.DpadUp);
        ProcessButton(buttons, XInputButtons.DpadDown, ref _dpadDownPressed, ControlInput.DpadDown);

        // Process analog triggers
        ProcessTrigger(state.Gamepad.LeftTrigger, ref _leftTriggerPressed, ControlInput.L2);
        ProcessTrigger(state.Gamepad.RightTrigger, ref _rightTriggerPressed, ControlInput.R2);

        // Process right stick Y for scrolling
        var rightStick = NormalizeStick(state.Gamepad.ThumbRX, state.Gamepad.ThumbRY);
        if (Math.Abs(rightStick.Y) > StickDeadzone)
        {
            AnalogInput?.Invoke(this, new ControllerInputEventArgs(
                ControlInput.RightStickY, true, rightStick.Y));
        }
    }

    private void ProcessButton(XInputButtons current, XInputButtons button, ref bool wasPressed, ControlInput input)
    {
        var isPressed = current.HasFlag(button);
        if (isPressed && !wasPressed)
        {
            wasPressed = true;
            InputPressed?.Invoke(this, new ControllerInputEventArgs(input, true));
        }
        else if (!isPressed && wasPressed)
        {
            wasPressed = false;
            InputReleased?.Invoke(this, new ControllerInputEventArgs(input, false));
        }
    }

    private void ProcessTrigger(byte value, ref bool wasPressed, ControlInput input)
    {
        var normalized = value / 255f;
        if (normalized >= TriggerPressThreshold && !wasPressed)
        {
            wasPressed = true;
            InputPressed?.Invoke(this, new ControllerInputEventArgs(input, true, normalized));
        }
        else if (normalized <= TriggerReleaseThreshold && wasPressed)
        {
            wasPressed = false;
            InputReleased?.Invoke(this, new ControllerInputEventArgs(input, false, normalized));
        }
    }

    private static (float X, float Y) NormalizeStick(short x, short y)
    {
        // Normalize to -1 to 1 range
        float normalizedX = x / 32768f;
        float normalizedY = y / 32768f;

        // Apply deadzone
        var magnitude = MathF.Sqrt(normalizedX * normalizedX + normalizedY * normalizedY);
        if (magnitude < StickDeadzone)
            return (0, 0);

        // Rescale to full range outside deadzone
        var scale = (magnitude - StickDeadzone) / (1 - StickDeadzone);
        return (normalizedX / magnitude * scale, normalizedY / magnitude * scale);
    }

    public void Dispose()
    {
        if (_disposed) return;
        _disposed = true;
        Stop();
        _pollTimer.Dispose();
    }
}
