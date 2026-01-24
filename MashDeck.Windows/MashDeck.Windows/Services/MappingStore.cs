using System.Text.Json;
using MashDeck.Windows.Models;

namespace MashDeck.Windows.Services;

/// <summary>
/// Service for persisting and loading controller mappings.
/// </summary>
public class MappingStore
{
    private readonly string _settingsPath;
    private readonly Dictionary<ControlInput, MappingAction> _mappings = new();
    private readonly Dictionary<RadialDirection, RadialMenuSlot> _radialSlots = new();

    public event Action? OnChange;

    /// <summary>
    /// Default mappings for a fresh installation.
    /// </summary>
    private static readonly Dictionary<ControlInput, MappingAction> DefaultMappings = new()
    {
        [ControlInput.L2] = MappingAction.DesktopLeft,
        [ControlInput.R2] = MappingAction.DesktopRight,
        [ControlInput.L1] = MappingAction.FromCombo(new KeyCombo("Tab", KeyModifier.Control | KeyModifier.Shift)),
        [ControlInput.R1] = MappingAction.FromCombo(new KeyCombo("Tab", KeyModifier.Control)),
        [ControlInput.X] = MappingAction.FromCombo(new KeyCombo("Tab", KeyModifier.Alt)),
        [ControlInput.Y] = MappingAction.FromCombo(new KeyCombo("F1", KeyModifier.Alt)),
        [ControlInput.Start] = MappingAction.FromCombo(new KeyCombo("Return")),
        [ControlInput.Select] = MappingAction.WindowCycle,
        [ControlInput.DpadUp] = MappingAction.FromCombo(new KeyCombo("Up")),
        [ControlInput.DpadDown] = MappingAction.FromCombo(new KeyCombo("Down")),
        [ControlInput.RightStickY] = MappingAction.ScrollY,
        [ControlInput.A] = MappingAction.RadialMenu,
        [ControlInput.B] = MappingAction.None,
        [ControlInput.L3] = MappingAction.None,
        [ControlInput.R3] = MappingAction.None,
    };

    public MappingStore()
    {
        var appData = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
        var mashDeckDir = Path.Combine(appData, "MashDeck");
        Directory.CreateDirectory(mashDeckDir);
        _settingsPath = Path.Combine(mashDeckDir, "settings.json");

        Load();
    }

    /// <summary>
    /// Get the action for a controller input.
    /// </summary>
    public MappingAction GetAction(ControlInput input)
    {
        if (_mappings.TryGetValue(input, out var action))
            return action;

        if (DefaultMappings.TryGetValue(input, out var defaultAction))
            return defaultAction;

        return MappingAction.None;
    }

    /// <summary>
    /// Set the action for a controller input.
    /// </summary>
    public void SetAction(ControlInput input, MappingAction action)
    {
        _mappings[input] = action;
        Save();
        OnChange?.Invoke();
    }

    /// <summary>
    /// Set multiple actions at once.
    /// </summary>
    public void SetActions(Dictionary<ControlInput, MappingAction> actions)
    {
        foreach (var (input, action) in actions)
            _mappings[input] = action;
        Save();
        OnChange?.Invoke();
    }

    /// <summary>
    /// Get all current mappings.
    /// </summary>
    public IReadOnlyDictionary<ControlInput, MappingAction> GetAllMappings()
    {
        var result = new Dictionary<ControlInput, MappingAction>();
        foreach (var input in ControlInputExtensions.All)
            result[input] = GetAction(input);
        return result;
    }

    /// <summary>
    /// Reset all mappings to defaults.
    /// </summary>
    public void ResetToDefaults()
    {
        _mappings.Clear();
        Save();
        OnChange?.Invoke();
    }

    /// <summary>
    /// Get a radial menu slot.
    /// </summary>
    public RadialMenuSlot GetRadialSlot(RadialDirection direction)
    {
        if (_radialSlots.TryGetValue(direction, out var slot))
            return slot;
        return new RadialMenuSlot(direction);
    }

    /// <summary>
    /// Set a radial menu slot.
    /// </summary>
    public void SetRadialSlot(RadialDirection direction, RadialMenuSlot slot)
    {
        _radialSlots[direction] = slot;
        Save();
        OnChange?.Invoke();
    }

    /// <summary>
    /// Get all radial menu slots.
    /// </summary>
    public IReadOnlyDictionary<RadialDirection, RadialMenuSlot> GetAllRadialSlots()
    {
        var result = new Dictionary<RadialDirection, RadialMenuSlot>();
        foreach (var dir in RadialDirectionExtensions.All)
            result[dir] = GetRadialSlot(dir);
        return result;
    }

    /// <summary>
    /// Export mappings to a JSON file.
    /// </summary>
    public void ExportMappings(string path)
    {
        var export = new Dictionary<string, object>
        {
            ["mappings"] = _mappings.ToDictionary(
                kv => kv.Key.ToString(),
                kv => kv.Value.StorageValue),
            ["radialSlots"] = _radialSlots.ToDictionary(
                kv => kv.Key.ToString(),
                kv => new
                {
                    action = kv.Value.Action.StorageValue,
                    label = kv.Value.Label,
                    icon = kv.Value.Icon,
                    color = kv.Value.Color,
                    imagePath = kv.Value.ImagePath
                })
        };

        var json = JsonSerializer.Serialize(export, new JsonSerializerOptions { WriteIndented = true });
        File.WriteAllText(path, json);
        AppLog.Info($"Exported mappings to {path}");
    }

    /// <summary>
    /// Import mappings from a JSON file.
    /// </summary>
    public void ImportMappings(string path)
    {
        try
        {
            var json = File.ReadAllText(path);
            var data = JsonSerializer.Deserialize<JsonElement>(json);

            if (data.TryGetProperty("mappings", out var mappingsEl))
            {
                foreach (var prop in mappingsEl.EnumerateObject())
                {
                    if (Enum.TryParse<ControlInput>(prop.Name, out var input))
                    {
                        var action = MappingAction.FromStorage(prop.Value.GetString());
                        _mappings[input] = action;
                    }
                }
            }

            if (data.TryGetProperty("radialSlots", out var radialEl))
            {
                foreach (var prop in radialEl.EnumerateObject())
                {
                    if (Enum.TryParse<RadialDirection>(prop.Name, out var dir))
                    {
                        var slot = new RadialMenuSlot(dir);
                        if (prop.Value.TryGetProperty("action", out var actionEl))
                            slot.Action = MappingAction.FromStorage(actionEl.GetString());
                        if (prop.Value.TryGetProperty("label", out var labelEl))
                            slot.Label = labelEl.GetString() ?? "";
                        if (prop.Value.TryGetProperty("icon", out var iconEl))
                            slot.Icon = iconEl.GetString() ?? "";
                        if (prop.Value.TryGetProperty("color", out var colorEl))
                            slot.Color = colorEl.GetString() ?? "#808080";
                        if (prop.Value.TryGetProperty("imagePath", out var imageEl))
                            slot.ImagePath = imageEl.GetString();
                        _radialSlots[dir] = slot;
                    }
                }
            }

            Save();
            OnChange?.Invoke();
            AppLog.Info($"Imported mappings from {path}");
        }
        catch (Exception ex)
        {
            AppLog.Error($"Failed to import mappings: {ex.Message}");
            throw;
        }
    }

    /// <summary>
    /// Get a summary of all mappings for display.
    /// </summary>
    public IEnumerable<string> GetMappingSummary()
    {
        foreach (var input in ControlInputExtensions.All)
        {
            var action = GetAction(input);
            if (action.Type != MappingActionType.None)
                yield return $"{input.Label()} → {action.Label}";
        }
    }

    private void Load()
    {
        if (!File.Exists(_settingsPath))
        {
            AppLog.Info("No settings file found, using defaults");
            return;
        }

        try
        {
            var json = File.ReadAllText(_settingsPath);
            var data = JsonSerializer.Deserialize<JsonElement>(json);

            if (data.TryGetProperty("mappings", out var mappingsEl))
            {
                foreach (var prop in mappingsEl.EnumerateObject())
                {
                    if (Enum.TryParse<ControlInput>(prop.Name, out var input))
                    {
                        var action = MappingAction.FromStorage(prop.Value.GetString());
                        _mappings[input] = action;
                    }
                }
            }

            if (data.TryGetProperty("radialSlots", out var radialEl))
            {
                foreach (var prop in radialEl.EnumerateObject())
                {
                    if (Enum.TryParse<RadialDirection>(prop.Name, out var dir))
                    {
                        var slot = new RadialMenuSlot(dir);
                        if (prop.Value.TryGetProperty("action", out var actionEl))
                            slot.Action = MappingAction.FromStorage(actionEl.GetString());
                        if (prop.Value.TryGetProperty("label", out var labelEl))
                            slot.Label = labelEl.GetString() ?? "";
                        if (prop.Value.TryGetProperty("icon", out var iconEl))
                            slot.Icon = iconEl.GetString() ?? "";
                        if (prop.Value.TryGetProperty("color", out var colorEl))
                            slot.Color = colorEl.GetString() ?? "#808080";
                        if (prop.Value.TryGetProperty("imagePath", out var imageEl))
                            slot.ImagePath = imageEl.GetString();
                        _radialSlots[dir] = slot;
                    }
                }
            }

            AppLog.Info("Loaded settings");
        }
        catch (Exception ex)
        {
            AppLog.Error($"Failed to load settings: {ex.Message}");
        }
    }

    private void Save()
    {
        try
        {
            var data = new Dictionary<string, object>
            {
                ["mappings"] = _mappings.ToDictionary(
                    kv => kv.Key.ToString(),
                    kv => kv.Value.StorageValue),
                ["radialSlots"] = _radialSlots.ToDictionary(
                    kv => kv.Key.ToString(),
                    kv => new
                    {
                        action = kv.Value.Action.StorageValue,
                        label = kv.Value.Label,
                        icon = kv.Value.Icon,
                        color = kv.Value.Color,
                        imagePath = kv.Value.ImagePath
                    })
            };

            var json = JsonSerializer.Serialize(data, new JsonSerializerOptions { WriteIndented = true });
            File.WriteAllText(_settingsPath, json);
        }
        catch (Exception ex)
        {
            AppLog.Error($"Failed to save settings: {ex.Message}");
        }
    }
}
