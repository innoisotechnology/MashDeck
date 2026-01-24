namespace MashDeck.Windows.Models;

/// <summary>
/// Represents a complete mapping from a controller input to an action.
/// </summary>
public class Mapping
{
    public ControlInput Input { get; set; }
    public MappingAction Action { get; set; }

    public Mapping(ControlInput input, MappingAction action)
    {
        Input = input;
        Action = action;
    }

    public string InputLabel => Input.Label();
    public string ActionLabel => Action.Label;

    public override string ToString() => $"{InputLabel} → {ActionLabel}";
}

/// <summary>
/// Represents the 8 radial menu directions.
/// </summary>
public enum RadialDirection
{
    N,   // Up
    NE,  // Up-Right
    E,   // Right
    SE,  // Down-Right
    S,   // Down
    SW,  // Down-Left
    W,   // Left
    NW   // Up-Left
}

public static class RadialDirectionExtensions
{
    /// <summary>
    /// Gets the angle in radians for the direction (0 = right, counter-clockwise).
    /// </summary>
    public static double AngleRadians(this RadialDirection dir) => dir switch
    {
        RadialDirection.N => Math.PI / 2,
        RadialDirection.NE => Math.PI / 4,
        RadialDirection.E => 0,
        RadialDirection.SE => -Math.PI / 4,
        RadialDirection.S => -Math.PI / 2,
        RadialDirection.SW => -3 * Math.PI / 4,
        RadialDirection.W => Math.PI,
        RadialDirection.NW => 3 * Math.PI / 4,
        _ => 0
    };

    /// <summary>
    /// Converts stick coordinates (-1 to 1) to a radial direction.
    /// Returns null if in the deadzone.
    /// </summary>
    public static RadialDirection? FromStick(double x, double y, double deadzone = 0.35)
    {
        var magnitude = Math.Sqrt(x * x + y * y);
        if (magnitude < deadzone)
            return null;

        var angle = Math.Atan2(y, x);
        var degrees = angle * 180 / Math.PI;

        // Normalize to 0-360
        if (degrees < 0) degrees += 360;

        // Map to 8 directions (each is 45 degrees)
        return degrees switch
        {
            >= 337.5 or < 22.5 => RadialDirection.E,
            >= 22.5 and < 67.5 => RadialDirection.NE,
            >= 67.5 and < 112.5 => RadialDirection.N,
            >= 112.5 and < 157.5 => RadialDirection.NW,
            >= 157.5 and < 202.5 => RadialDirection.W,
            >= 202.5 and < 247.5 => RadialDirection.SW,
            >= 247.5 and < 292.5 => RadialDirection.S,
            >= 292.5 and < 337.5 => RadialDirection.SE,
            _ => RadialDirection.E
        };
    }

    /// <summary>
    /// Returns all directions in order.
    /// </summary>
    public static IEnumerable<RadialDirection> All => Enum.GetValues<RadialDirection>();
}

/// <summary>
/// Represents a slot in the radial menu.
/// </summary>
public class RadialMenuSlot
{
    public RadialDirection Direction { get; set; }
    public MappingAction Action { get; set; }
    public string Label { get; set; }
    public string Icon { get; set; }       // Icon name or character
    public string Color { get; set; }      // Hex color
    public string? ImagePath { get; set; } // Optional custom image path

    public RadialMenuSlot(RadialDirection direction)
    {
        Direction = direction;
        Action = MappingAction.None;
        Label = "";
        Icon = "";
        Color = "#808080";
    }

    /// <summary>
    /// Display label, falling back to action label if custom label is empty.
    /// </summary>
    public string DisplayLabel => string.IsNullOrWhiteSpace(Label) ? Action.Label : Label;
}
