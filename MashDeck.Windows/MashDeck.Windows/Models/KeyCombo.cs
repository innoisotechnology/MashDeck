namespace MashDeck.Windows.Models;

/// <summary>
/// Represents keyboard modifiers for key combinations.
/// </summary>
[Flags]
public enum KeyModifier
{
    None = 0,
    Control = 1,
    Alt = 2,      // Option on macOS
    Shift = 4,
    Win = 8       // Command on macOS
}

public static class KeyModifierExtensions
{
    public static string DisplayName(this KeyModifier modifier) => modifier switch
    {
        KeyModifier.Control => "Ctrl",
        KeyModifier.Alt => "Alt",
        KeyModifier.Shift => "Shift",
        KeyModifier.Win => "Win",
        _ => ""
    };

    public static string Symbol(this KeyModifier modifier) => modifier switch
    {
        KeyModifier.Control => "⌃",
        KeyModifier.Alt => "⎇",
        KeyModifier.Shift => "⇧",
        KeyModifier.Win => "⊞",
        _ => ""
    };

    public static char CompactToken(this KeyModifier modifier) => modifier switch
    {
        KeyModifier.Control => 'C',
        KeyModifier.Alt => 'A',     // A for Alt (was O for Option on macOS)
        KeyModifier.Shift => 'S',
        KeyModifier.Win => 'W',     // W for Win (was M for Command on macOS)
        _ => ' '
    };

    public static KeyModifier FromCompactToken(char token) => token switch
    {
        'C' => KeyModifier.Control,
        'A' => KeyModifier.Alt,
        'O' => KeyModifier.Alt,     // Support macOS format
        'S' => KeyModifier.Shift,
        'W' => KeyModifier.Win,
        'M' => KeyModifier.Win,     // Support macOS format
        _ => KeyModifier.None
    };
}

/// <summary>
/// Represents a keyboard shortcut combination (key + modifiers).
/// </summary>
public class KeyCombo : IEquatable<KeyCombo>
{
    public string Key { get; }
    public KeyModifier Modifiers { get; }

    public KeyCombo(string key, KeyModifier modifiers = KeyModifier.None)
    {
        Key = NormalizeKey(key);
        Modifiers = modifiers;
    }

    /// <summary>
    /// Human-readable representation like "Ctrl+Alt+Tab"
    /// </summary>
    public string HumanReadable
    {
        get
        {
            var parts = new List<string>();
            if (Modifiers.HasFlag(KeyModifier.Control)) parts.Add("Ctrl");
            if (Modifiers.HasFlag(KeyModifier.Alt)) parts.Add("Alt");
            if (Modifiers.HasFlag(KeyModifier.Shift)) parts.Add("Shift");
            if (Modifiers.HasFlag(KeyModifier.Win)) parts.Add("Win");
            parts.Add(Key);
            return string.Join("+", parts);
        }
    }

    /// <summary>
    /// Symbol-based representation using keyboard symbols
    /// </summary>
    public string Symbols
    {
        get
        {
            var parts = new List<string>();
            if (Modifiers.HasFlag(KeyModifier.Control)) parts.Add("⌃");
            if (Modifiers.HasFlag(KeyModifier.Alt)) parts.Add("⎇");
            if (Modifiers.HasFlag(KeyModifier.Shift)) parts.Add("⇧");
            if (Modifiers.HasFlag(KeyModifier.Win)) parts.Add("⊞");
            parts.Add(Key);
            return string.Join("", parts);
        }
    }

    /// <summary>
    /// Compact token format for storage: "C-A-S:Tab"
    /// </summary>
    public string CompactToken
    {
        get
        {
            var mods = new List<char>();
            if (Modifiers.HasFlag(KeyModifier.Control)) mods.Add('C');
            if (Modifiers.HasFlag(KeyModifier.Alt)) mods.Add('A');
            if (Modifiers.HasFlag(KeyModifier.Shift)) mods.Add('S');
            if (Modifiers.HasFlag(KeyModifier.Win)) mods.Add('W');

            if (mods.Count == 0)
                return Key;

            return string.Join("-", mods) + ":" + Key;
        }
    }

    /// <summary>
    /// Parse a compact token like "C-A:Tab" into a KeyCombo
    /// </summary>
    public static KeyCombo? FromCompactToken(string token)
    {
        if (string.IsNullOrWhiteSpace(token))
            return null;

        var colonIndex = token.IndexOf(':');
        if (colonIndex == -1)
        {
            // No modifiers, just a key
            if (IsValidKeyToken(token))
                return new KeyCombo(token);
            return null;
        }

        var modPart = token[..colonIndex];
        var keyPart = token[(colonIndex + 1)..];

        if (!IsValidKeyToken(keyPart))
            return null;

        var modifiers = KeyModifier.None;
        foreach (var modToken in modPart.Split('-'))
        {
            if (modToken.Length == 1)
            {
                modifiers |= KeyModifierExtensions.FromCompactToken(modToken[0]);
            }
        }

        return new KeyCombo(keyPart, modifiers);
    }

    /// <summary>
    /// Normalizes a key name to standard form.
    /// </summary>
    public static string NormalizeKey(string key)
    {
        if (string.IsNullOrWhiteSpace(key))
            return key;

        // Handle single character keys
        if (key.Length == 1)
            return key.ToUpperInvariant();

        // Normalize common aliases
        return key.ToLowerInvariant() switch
        {
            "return" or "enter" => "Return",
            "esc" or "escape" => "Escape",
            "tab" => "Tab",
            "space" or "spacebar" => "Space",
            "backspace" or "back" => "Backspace",
            "delete" or "del" => "Delete",
            "up" or "arrowup" => "Up",
            "down" or "arrowdown" => "Down",
            "left" or "arrowleft" => "Left",
            "right" or "arrowright" => "Right",
            "home" => "Home",
            "end" => "End",
            "pageup" or "pgup" => "PageUp",
            "pagedown" or "pgdn" => "PageDown",
            "insert" or "ins" => "Insert",
            "f1" => "F1", "f2" => "F2", "f3" => "F3", "f4" => "F4",
            "f5" => "F5", "f6" => "F6", "f7" => "F7", "f8" => "F8",
            "f9" => "F9", "f10" => "F10", "f11" => "F11", "f12" => "F12",
            "f13" => "F13", "f14" => "F14", "f15" => "F15", "f16" => "F16",
            "f17" => "F17", "f18" => "F18", "f19" => "F19", "f20" => "F20",
            "printscreen" or "prtsc" => "PrintScreen",
            "scrolllock" => "ScrollLock",
            "pause" => "Pause",
            "numlock" => "NumLock",
            "capslock" => "CapsLock",
            _ => key
        };
    }

    /// <summary>
    /// Check if a key token is valid.
    /// </summary>
    public static bool IsValidKeyToken(string key)
    {
        if (string.IsNullOrWhiteSpace(key))
            return false;

        // Single character keys (A-Z, 0-9, symbols)
        if (key.Length == 1)
            return true;

        // Named keys
        var validKeys = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
        {
            "Return", "Enter", "Escape", "Tab", "Space", "Backspace", "Delete",
            "Up", "Down", "Left", "Right", "Home", "End", "PageUp", "PageDown",
            "Insert", "PrintScreen", "ScrollLock", "Pause", "NumLock", "CapsLock",
            "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10",
            "F11", "F12", "F13", "F14", "F15", "F16", "F17", "F18", "F19", "F20"
        };

        return validKeys.Contains(key);
    }

    public bool Equals(KeyCombo? other)
    {
        if (other is null) return false;
        return Key.Equals(other.Key, StringComparison.OrdinalIgnoreCase) && Modifiers == other.Modifiers;
    }

    public override bool Equals(object? obj) => Equals(obj as KeyCombo);

    public override int GetHashCode() => HashCode.Combine(Key.ToUpperInvariant(), Modifiers);

    public override string ToString() => HumanReadable;
}
