using MashDeck.Windows.Models;

namespace MashDeck.Windows.Tests;

public class KeyComboTests
{
    [Fact]
    public void KeyCombo_HumanReadable_NoModifiers()
    {
        var combo = new KeyCombo("Tab");
        Assert.Equal("Tab", combo.HumanReadable);
    }

    [Fact]
    public void KeyCombo_HumanReadable_WithModifiers()
    {
        var combo = new KeyCombo("Tab", KeyModifier.Control | KeyModifier.Alt);
        Assert.Equal("Ctrl+Alt+Tab", combo.HumanReadable);
    }

    [Fact]
    public void KeyCombo_CompactToken_NoModifiers()
    {
        var combo = new KeyCombo("Return");
        Assert.Equal("Return", combo.CompactToken);
    }

    [Fact]
    public void KeyCombo_CompactToken_WithModifiers()
    {
        var combo = new KeyCombo("Tab", KeyModifier.Control | KeyModifier.Shift);
        Assert.Equal("C-S:Tab", combo.CompactToken);
    }

    [Fact]
    public void KeyCombo_FromCompactToken_NoModifiers()
    {
        var combo = KeyCombo.FromCompactToken("Tab");
        Assert.NotNull(combo);
        Assert.Equal("Tab", combo.Key);
        Assert.Equal(KeyModifier.None, combo.Modifiers);
    }

    [Fact]
    public void KeyCombo_FromCompactToken_WithModifiers()
    {
        var combo = KeyCombo.FromCompactToken("C-A:Tab");
        Assert.NotNull(combo);
        Assert.Equal("Tab", combo.Key);
        Assert.True(combo.Modifiers.HasFlag(KeyModifier.Control));
        Assert.True(combo.Modifiers.HasFlag(KeyModifier.Alt));
    }

    [Fact]
    public void KeyCombo_FromCompactToken_MacOSFormat()
    {
        // Support macOS format (O for Option = Alt, M for Command = Win)
        var combo = KeyCombo.FromCompactToken("C-O-M:Tab");
        Assert.NotNull(combo);
        Assert.Equal("Tab", combo.Key);
        Assert.True(combo.Modifiers.HasFlag(KeyModifier.Control));
        Assert.True(combo.Modifiers.HasFlag(KeyModifier.Alt));
        Assert.True(combo.Modifiers.HasFlag(KeyModifier.Win));
    }

    [Fact]
    public void KeyCombo_NormalizeKey_Lowercase()
    {
        var combo = new KeyCombo("tab");
        Assert.Equal("Tab", combo.Key);
    }

    [Fact]
    public void KeyCombo_NormalizeKey_Aliases()
    {
        Assert.Equal("Return", new KeyCombo("enter").Key);
        Assert.Equal("Escape", new KeyCombo("esc").Key);
        Assert.Equal("Up", new KeyCombo("arrowup").Key);
    }

    [Fact]
    public void KeyCombo_Equality()
    {
        var combo1 = new KeyCombo("Tab", KeyModifier.Control);
        var combo2 = new KeyCombo("Tab", KeyModifier.Control);
        Assert.Equal(combo1, combo2);
    }
}

public class MappingActionTests
{
    [Fact]
    public void MappingAction_Combo_StorageValue()
    {
        var combo = new KeyCombo("Tab", KeyModifier.Alt);
        var action = MappingAction.FromCombo(combo);

        Assert.Equal("combo:A:Tab", action.StorageValue);
    }

    [Fact]
    public void MappingAction_FromStorage_Combo()
    {
        var action = MappingAction.FromStorage("combo:C-A:Tab");

        Assert.Equal(MappingActionType.Combo, action.Type);
        Assert.NotNull(action.Combo);
        Assert.Equal("Tab", action.Combo.Key);
        Assert.True(action.Combo.Modifiers.HasFlag(KeyModifier.Control));
        Assert.True(action.Combo.Modifiers.HasFlag(KeyModifier.Alt));
    }

    [Fact]
    public void MappingAction_FromStorage_DesktopLeft()
    {
        var action = MappingAction.FromStorage("desktopLeft");
        Assert.Equal(MappingActionType.DesktopLeft, action.Type);
    }

    [Fact]
    public void MappingAction_FromStorage_LegacySpaceLeft()
    {
        // Support macOS format
        var action = MappingAction.FromStorage("spaceLeft");
        Assert.Equal(MappingActionType.DesktopLeft, action.Type);
    }

    [Fact]
    public void MappingAction_Label()
    {
        Assert.Equal("Desktop Left", MappingAction.DesktopLeft.Label);
        Assert.Equal("Cycle Windows", MappingAction.WindowCycle.Label);
        Assert.Equal("(None)", MappingAction.None.Label);
    }
}

public class RadialDirectionTests
{
    [Fact]
    public void RadialDirection_FromStick_Center()
    {
        var dir = RadialDirectionExtensions.FromStick(0, 0);
        Assert.Null(dir);
    }

    [Fact]
    public void RadialDirection_FromStick_Right()
    {
        var dir = RadialDirectionExtensions.FromStick(1, 0);
        Assert.Equal(RadialDirection.E, dir);
    }

    [Fact]
    public void RadialDirection_FromStick_Up()
    {
        var dir = RadialDirectionExtensions.FromStick(0, 1);
        Assert.Equal(RadialDirection.N, dir);
    }

    [Fact]
    public void RadialDirection_FromStick_UpRight()
    {
        var dir = RadialDirectionExtensions.FromStick(0.7, 0.7);
        Assert.Equal(RadialDirection.NE, dir);
    }

    [Fact]
    public void RadialDirection_FromStick_Deadzone()
    {
        var dir = RadialDirectionExtensions.FromStick(0.2, 0.2);
        Assert.Null(dir);
    }
}
