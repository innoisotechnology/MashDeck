using System.Runtime.InteropServices;
using MashDeck.Windows.Models;

namespace MashDeck.Windows.Services;

/// <summary>
/// Service for simulating keyboard input using Windows SendInput API.
/// </summary>
public class KeyboardService
{
    // SendInput structures and constants
    private const int INPUT_KEYBOARD = 1;
    private const uint KEYEVENTF_KEYUP = 0x0002;
    private const uint KEYEVENTF_EXTENDEDKEY = 0x0001;

    [StructLayout(LayoutKind.Sequential)]
    private struct INPUT
    {
        public int type;
        public INPUTUNION u;
    }

    [StructLayout(LayoutKind.Explicit)]
    private struct INPUTUNION
    {
        [FieldOffset(0)]
        public KEYBDINPUT ki;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct KEYBDINPUT
    {
        public ushort wVk;
        public ushort wScan;
        public uint dwFlags;
        public uint time;
        public IntPtr dwExtraInfo;
    }

    [DllImport("user32.dll", SetLastError = true)]
    private static extern uint SendInput(uint nInputs, INPUT[] pInputs, int cbSize);

    [DllImport("user32.dll")]
    private static extern IntPtr GetMessageExtraInfo();

    // Virtual key codes
    private static readonly Dictionary<string, ushort> VirtualKeyCodes = new(StringComparer.OrdinalIgnoreCase)
    {
        // Letters
        ["A"] = 0x41, ["B"] = 0x42, ["C"] = 0x43, ["D"] = 0x44, ["E"] = 0x45,
        ["F"] = 0x46, ["G"] = 0x47, ["H"] = 0x48, ["I"] = 0x49, ["J"] = 0x4A,
        ["K"] = 0x4B, ["L"] = 0x4C, ["M"] = 0x4D, ["N"] = 0x4E, ["O"] = 0x4F,
        ["P"] = 0x50, ["Q"] = 0x51, ["R"] = 0x52, ["S"] = 0x53, ["T"] = 0x54,
        ["U"] = 0x55, ["V"] = 0x56, ["W"] = 0x57, ["X"] = 0x58, ["Y"] = 0x59, ["Z"] = 0x5A,

        // Numbers
        ["0"] = 0x30, ["1"] = 0x31, ["2"] = 0x32, ["3"] = 0x33, ["4"] = 0x34,
        ["5"] = 0x35, ["6"] = 0x36, ["7"] = 0x37, ["8"] = 0x38, ["9"] = 0x39,

        // Function keys
        ["F1"] = 0x70, ["F2"] = 0x71, ["F3"] = 0x72, ["F4"] = 0x73,
        ["F5"] = 0x74, ["F6"] = 0x75, ["F7"] = 0x76, ["F8"] = 0x77,
        ["F9"] = 0x78, ["F10"] = 0x79, ["F11"] = 0x7A, ["F12"] = 0x7B,
        ["F13"] = 0x7C, ["F14"] = 0x7D, ["F15"] = 0x7E, ["F16"] = 0x7F,
        ["F17"] = 0x80, ["F18"] = 0x81, ["F19"] = 0x82, ["F20"] = 0x83,

        // Special keys
        ["Return"] = 0x0D, ["Enter"] = 0x0D,
        ["Tab"] = 0x09,
        ["Space"] = 0x20,
        ["Backspace"] = 0x08,
        ["Delete"] = 0x2E,
        ["Escape"] = 0x1B,
        ["Insert"] = 0x2D,
        ["Home"] = 0x24,
        ["End"] = 0x23,
        ["PageUp"] = 0x21,
        ["PageDown"] = 0x22,

        // Arrow keys
        ["Up"] = 0x26,
        ["Down"] = 0x28,
        ["Left"] = 0x25,
        ["Right"] = 0x27,

        // Modifier keys (for completeness)
        ["Control"] = 0xA2, ["Ctrl"] = 0xA2,
        ["Alt"] = 0xA4,
        ["Shift"] = 0xA0,
        ["Win"] = 0x5B, ["Windows"] = 0x5B,

        // Misc
        ["PrintScreen"] = 0x2C,
        ["ScrollLock"] = 0x91,
        ["Pause"] = 0x13,
        ["NumLock"] = 0x90,
        ["CapsLock"] = 0x14,

        // Symbols
        [";"] = 0xBA, [":"] = 0xBA,
        ["="] = 0xBB, ["+"] = 0xBB,
        [","] = 0xBC, ["<"] = 0xBC,
        ["-"] = 0xBD, ["_"] = 0xBD,
        ["."] = 0xBE, [">"] = 0xBE,
        ["/"] = 0xBF, ["?"] = 0xBF,
        ["`"] = 0xC0, ["~"] = 0xC0,
        ["["] = 0xDB, ["{"] = 0xDB,
        ["\\"] = 0xDC, ["|"] = 0xDC,
        ["]"] = 0xDD, ["}"] = 0xDD,
        ["'"] = 0xDE, ["\""] = 0xDE,
    };

    // Extended keys that need KEYEVENTF_EXTENDEDKEY flag
    private static readonly HashSet<ushort> ExtendedKeys = new()
    {
        0x21, 0x22, 0x23, 0x24, // PageUp, PageDown, End, Home
        0x25, 0x26, 0x27, 0x28, // Arrow keys
        0x2D, 0x2E,             // Insert, Delete
        0x5B, 0x5C,             // Win keys
    };

    /// <summary>
    /// Send a key combination (press and release).
    /// </summary>
    public void SendCombo(KeyCombo combo)
    {
        if (!VirtualKeyCodes.TryGetValue(combo.Key, out var vk))
        {
            AppLog.Warn($"Unknown key: {combo.Key}");
            return;
        }

        var modifiers = GetModifierVirtualKeys(combo.Modifiers);
        var inputs = new List<INPUT>();

        // Press modifiers
        foreach (var mod in modifiers)
            inputs.Add(CreateKeyInput(mod, false));

        // Press main key
        inputs.Add(CreateKeyInput(vk, false));

        // Release main key
        inputs.Add(CreateKeyInput(vk, true));

        // Release modifiers (reverse order)
        for (int i = modifiers.Count - 1; i >= 0; i--)
            inputs.Add(CreateKeyInput(modifiers[i], true));

        var inputArray = inputs.ToArray();
        var result = SendInput((uint)inputArray.Length, inputArray, Marshal.SizeOf<INPUT>());

        if (result != inputArray.Length)
        {
            var error = Marshal.GetLastWin32Error();
            AppLog.Error($"SendInput failed. Error: {error}");
        }
        else
        {
            AppLog.Debug($"Sent combo: {combo.HumanReadable}");
        }
    }

    /// <summary>
    /// Send a scroll wheel event.
    /// </summary>
    public void SendScroll(int deltaY)
    {
        // Use mouse_event for scroll (SendInput scroll is more complex)
        MouseEvent(0x0800, 0, 0, deltaY * 120, 0);
        AppLog.Debug($"Sent scroll: {deltaY}");
    }

    [DllImport("user32.dll")]
    private static extern void mouse_event(uint dwFlags, int dx, int dy, int dwData, int dwExtraInfo);

    private static void MouseEvent(uint flags, int dx, int dy, int data, int extra)
    {
        mouse_event(flags, dx, dy, data, extra);
    }

    /// <summary>
    /// Check if a key name is valid.
    /// </summary>
    public static bool IsValidKey(string key)
    {
        return VirtualKeyCodes.ContainsKey(key);
    }

    private static List<ushort> GetModifierVirtualKeys(KeyModifier modifiers)
    {
        var result = new List<ushort>();
        if (modifiers.HasFlag(KeyModifier.Control)) result.Add(0xA2); // VK_LCONTROL
        if (modifiers.HasFlag(KeyModifier.Alt)) result.Add(0xA4);     // VK_LMENU
        if (modifiers.HasFlag(KeyModifier.Shift)) result.Add(0xA0);   // VK_LSHIFT
        if (modifiers.HasFlag(KeyModifier.Win)) result.Add(0x5B);     // VK_LWIN
        return result;
    }

    private static INPUT CreateKeyInput(ushort vk, bool keyUp)
    {
        var flags = keyUp ? KEYEVENTF_KEYUP : 0u;
        if (ExtendedKeys.Contains(vk))
            flags |= KEYEVENTF_EXTENDEDKEY;

        return new INPUT
        {
            type = INPUT_KEYBOARD,
            u = new INPUTUNION
            {
                ki = new KEYBDINPUT
                {
                    wVk = vk,
                    wScan = 0,
                    dwFlags = flags,
                    time = 0,
                    dwExtraInfo = GetMessageExtraInfo()
                }
            }
        };
    }
}
