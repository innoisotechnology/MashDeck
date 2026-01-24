using System.Windows;
using MashDeck.Windows.Models;
using MashDeck.Windows.Services;

namespace MashDeck.Windows.Views;

/// <summary>
/// Window for the radial menu overlay.
/// </summary>
public partial class RadialMenuWindow : Window
{
    private readonly MappingStore _mappingStore;

    public RadialMenuWindow(MappingStore mappingStore)
    {
        InitializeComponent();
        _mappingStore = mappingStore;

        // Load slots on show
        IsVisibleChanged += (s, e) =>
        {
            if (IsVisible)
            {
                RefreshSlots();
                CenterOnScreen();
            }
        };
    }

    /// <summary>
    /// Update the radial menu direction from controller stick input.
    /// </summary>
    public void UpdateDirection(float x, float y)
    {
        RadialMenu.UpdateDirection(x, y);
    }

    /// <summary>
    /// Get the currently selected action.
    /// </summary>
    public MappingAction? GetSelectedAction()
    {
        var direction = RadialMenu.SelectedDirection;
        if (direction == null)
            return null;

        var slot = _mappingStore.GetRadialSlot(direction.Value);
        return slot.Action;
    }

    private void RefreshSlots()
    {
        var slots = _mappingStore.GetAllRadialSlots();
        RadialMenu.SetSlots(slots.Values.ToList());
    }

    private void CenterOnScreen()
    {
        var screenWidth = SystemParameters.PrimaryScreenWidth;
        var screenHeight = SystemParameters.PrimaryScreenHeight;
        Left = (screenWidth - Width) / 2;
        Top = (screenHeight - Height) / 2;
    }
}
