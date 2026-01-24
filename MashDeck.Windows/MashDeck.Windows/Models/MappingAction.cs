namespace MashDeck.Windows.Models;

/// <summary>
/// Represents the type of action that can be performed.
/// </summary>
public enum MappingActionType
{
    None,
    Combo,          // Keyboard shortcut
    DesktopLeft,    // Switch to left virtual desktop
    DesktopRight,   // Switch to right virtual desktop
    WindowCycle,    // Cycle windows in current desktop
    ToggleEnabled,  // Enable/disable the mapper
    RadialMenu,     // Open radial menu
    Command,        // Execute shell command
    ScrollY         // Variable speed scrolling
}

/// <summary>
/// Represents an action that can be mapped to a controller input.
/// </summary>
public class MappingAction : IEquatable<MappingAction>
{
    public MappingActionType Type { get; }
    public KeyCombo? Combo { get; }
    public string? CommandText { get; }

    private MappingAction(MappingActionType type, KeyCombo? combo = null, string? commandText = null)
    {
        Type = type;
        Combo = combo;
        CommandText = commandText;
    }

    // Factory methods
    public static MappingAction None => new(MappingActionType.None);
    public static MappingAction DesktopLeft => new(MappingActionType.DesktopLeft);
    public static MappingAction DesktopRight => new(MappingActionType.DesktopRight);
    public static MappingAction WindowCycle => new(MappingActionType.WindowCycle);
    public static MappingAction ToggleEnabled => new(MappingActionType.ToggleEnabled);
    public static MappingAction RadialMenu => new(MappingActionType.RadialMenu);
    public static MappingAction ScrollY => new(MappingActionType.ScrollY);

    public static MappingAction FromCombo(KeyCombo combo) =>
        new(MappingActionType.Combo, combo);

    public static MappingAction FromCommand(string command) =>
        new(MappingActionType.Command, commandText: command);

    /// <summary>
    /// Human-readable label for display.
    /// </summary>
    public string Label => Type switch
    {
        MappingActionType.None => "(None)",
        MappingActionType.Combo => Combo?.HumanReadable ?? "(Invalid Combo)",
        MappingActionType.DesktopLeft => "Desktop Left",
        MappingActionType.DesktopRight => "Desktop Right",
        MappingActionType.WindowCycle => "Cycle Windows",
        MappingActionType.ToggleEnabled => "Toggle Mapper",
        MappingActionType.RadialMenu => "Radial Menu",
        MappingActionType.Command => $"Run: {TruncateCommand(CommandText ?? "")}",
        MappingActionType.ScrollY => "Scroll (Analog)",
        _ => Type.ToString()
    };

    /// <summary>
    /// Serializes the action to a storage string.
    /// </summary>
    public string StorageValue => Type switch
    {
        MappingActionType.None => "none",
        MappingActionType.Combo => $"combo:{Combo?.CompactToken ?? ""}",
        MappingActionType.DesktopLeft => "desktopLeft",
        MappingActionType.DesktopRight => "desktopRight",
        MappingActionType.WindowCycle => "windowCycle",
        MappingActionType.ToggleEnabled => "toggleEnabled",
        MappingActionType.RadialMenu => "radialMenu",
        MappingActionType.Command => $"command:{Convert.ToBase64String(System.Text.Encoding.UTF8.GetBytes(CommandText ?? ""))}",
        MappingActionType.ScrollY => "scrollY",
        _ => "none"
    };

    /// <summary>
    /// Deserializes an action from a storage string.
    /// </summary>
    public static MappingAction FromStorage(string? value)
    {
        if (string.IsNullOrWhiteSpace(value))
            return None;

        // Handle legacy macOS format
        value = value.Replace("spaceLeft", "desktopLeft")
                     .Replace("spaceRight", "desktopRight");

        if (value.StartsWith("combo:"))
        {
            var token = value[6..];
            var combo = KeyCombo.FromCompactToken(token);
            return combo != null ? FromCombo(combo) : None;
        }

        if (value.StartsWith("command:"))
        {
            try
            {
                var base64 = value[8..];
                var bytes = Convert.FromBase64String(base64);
                var command = System.Text.Encoding.UTF8.GetString(bytes);
                return FromCommand(command);
            }
            catch
            {
                return None;
            }
        }

        return value switch
        {
            "none" => None,
            "desktopLeft" => DesktopLeft,
            "desktopRight" => DesktopRight,
            "windowCycle" => WindowCycle,
            "toggleEnabled" => ToggleEnabled,
            "radialMenu" => RadialMenu,
            "scrollY" => ScrollY,
            _ => None
        };
    }

    private static string TruncateCommand(string command)
    {
        const int maxLength = 30;
        if (command.Length <= maxLength)
            return command;
        return command[..(maxLength - 3)] + "...";
    }

    public bool Equals(MappingAction? other)
    {
        if (other is null) return false;
        if (Type != other.Type) return false;
        return Type switch
        {
            MappingActionType.Combo => Combo?.Equals(other.Combo) == true,
            MappingActionType.Command => CommandText == other.CommandText,
            _ => true
        };
    }

    public override bool Equals(object? obj) => Equals(obj as MappingAction);

    public override int GetHashCode() => Type switch
    {
        MappingActionType.Combo => HashCode.Combine(Type, Combo),
        MappingActionType.Command => HashCode.Combine(Type, CommandText),
        _ => Type.GetHashCode()
    };

    public override string ToString() => Label;
}
