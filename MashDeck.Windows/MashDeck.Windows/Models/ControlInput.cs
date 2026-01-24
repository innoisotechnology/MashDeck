namespace MashDeck.Windows.Models;

/// <summary>
/// Represents all supported controller inputs.
/// Maps to gamepad buttons and axes for Xbox/XInput compatible controllers.
/// </summary>
public enum ControlInput
{
    A,
    B,
    X,
    Y,
    L1,      // Left bumper
    L2,      // Left trigger
    R1,      // Right bumper
    R2,      // Right trigger
    L3,      // Left stick click
    R3,      // Right stick click
    Start,
    Select,  // Back button on Xbox controllers
    DpadUp,
    DpadDown,
    RightStickY  // For scroll mapping
}

public static class ControlInputExtensions
{
    /// <summary>
    /// Returns a human-readable label for the control input.
    /// </summary>
    public static string Label(this ControlInput input) => input switch
    {
        ControlInput.A => "A Button",
        ControlInput.B => "B Button",
        ControlInput.X => "X Button",
        ControlInput.Y => "Y Button",
        ControlInput.L1 => "Left Bumper (LB)",
        ControlInput.L2 => "Left Trigger (LT)",
        ControlInput.R1 => "Right Bumper (RB)",
        ControlInput.R2 => "Right Trigger (RT)",
        ControlInput.L3 => "Left Stick Click (LS)",
        ControlInput.R3 => "Right Stick Click (RS)",
        ControlInput.Start => "Start / Menu",
        ControlInput.Select => "Select / View",
        ControlInput.DpadUp => "D-Pad Up",
        ControlInput.DpadDown => "D-Pad Down",
        ControlInput.RightStickY => "Right Stick Y-Axis",
        _ => input.ToString()
    };

    /// <summary>
    /// Returns all control inputs.
    /// </summary>
    public static IEnumerable<ControlInput> All => Enum.GetValues<ControlInput>();
}
