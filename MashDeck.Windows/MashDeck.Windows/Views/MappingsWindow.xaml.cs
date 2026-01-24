using System.ComponentModel;
using System.Windows;
using System.Windows.Controls;
using Microsoft.Win32;
using MashDeck.Windows.Models;
using MashDeck.Windows.Services;

namespace MashDeck.Windows.Views;

/// <summary>
/// View model for a single mapping row.
/// </summary>
public class MappingViewModel : INotifyPropertyChanged
{
    private readonly MappingStore _store;
    private MappingAction _selectedAction;

    public ControlInput Input { get; }
    public string InputLabel => Input.Label();

    public MappingAction SelectedAction
    {
        get => _selectedAction;
        set
        {
            if (_selectedAction != value)
            {
                _selectedAction = value;
                _store.SetAction(Input, value);
                OnPropertyChanged(nameof(SelectedAction));
                OnPropertyChanged(nameof(ShowEditButton));
            }
        }
    }

    public Visibility ShowEditButton => _selectedAction.Type == MappingActionType.Combo
        ? Visibility.Visible
        : Visibility.Collapsed;

    public List<MappingAction> AvailableActions { get; }

    public event PropertyChangedEventHandler? PropertyChanged;

    public MappingViewModel(ControlInput input, MappingStore store)
    {
        Input = input;
        _store = store;
        _selectedAction = store.GetAction(input);

        // Build list of available actions
        AvailableActions = new List<MappingAction>
        {
            MappingAction.None,
            MappingAction.DesktopLeft,
            MappingAction.DesktopRight,
            MappingAction.WindowCycle,
            MappingAction.ToggleEnabled,
            MappingAction.RadialMenu,
            MappingAction.ScrollY,
        };

        // Add common keyboard shortcuts
        AddComboOption("Tab", KeyModifier.Alt);                // Alt+Tab
        AddComboOption("Tab", KeyModifier.Control);            // Ctrl+Tab
        AddComboOption("Tab", KeyModifier.Control | KeyModifier.Shift); // Ctrl+Shift+Tab
        AddComboOption("Return");                              // Enter
        AddComboOption("Escape");                              // Escape
        AddComboOption("Space");                               // Space
        AddComboOption("Up");                                  // Arrow Up
        AddComboOption("Down");                                // Arrow Down
        AddComboOption("Left");                                // Arrow Left
        AddComboOption("Right");                               // Arrow Right
        AddComboOption("F1", KeyModifier.Alt);                 // Alt+F1
        AddComboOption("F4", KeyModifier.Alt);                 // Alt+F4

        // Make sure current action is in the list
        if (!AvailableActions.Any(a => a.Equals(_selectedAction)))
        {
            AvailableActions.Add(_selectedAction);
        }
    }

    private void AddComboOption(string key, KeyModifier modifiers = KeyModifier.None)
    {
        AvailableActions.Add(MappingAction.FromCombo(new KeyCombo(key, modifiers)));
    }

    protected void OnPropertyChanged(string name) =>
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));
}

/// <summary>
/// Window for configuring controller mappings.
/// </summary>
public partial class MappingsWindow : Window
{
    private readonly MappingStore _mappingStore;
    private readonly List<MappingViewModel> _viewModels = new();

    public MappingsWindow(MappingStore mappingStore)
    {
        InitializeComponent();
        _mappingStore = mappingStore;

        // Create view models for each input
        foreach (var input in ControlInputExtensions.All)
        {
            _viewModels.Add(new MappingViewModel(input, mappingStore));
        }

        MappingsList.ItemsSource = _viewModels;
    }

    private void EditCombo_Click(object sender, RoutedEventArgs e)
    {
        if (sender is Button button && button.Tag is MappingViewModel vm)
        {
            var dialog = new ComboEditorDialog(vm.SelectedAction.Combo);
            dialog.Owner = this;

            if (dialog.ShowDialog() == true && dialog.Result != null)
            {
                vm.SelectedAction = MappingAction.FromCombo(dialog.Result);
            }
        }
    }

    private void Import_Click(object sender, RoutedEventArgs e)
    {
        var dialog = new OpenFileDialog
        {
            Filter = "JSON files (*.json)|*.json|All files (*.*)|*.*",
            Title = "Import Mappings"
        };

        if (dialog.ShowDialog() == true)
        {
            try
            {
                _mappingStore.ImportMappings(dialog.FileName);
                RefreshList();
                MessageBox.Show("Mappings imported successfully!", "Import", MessageBoxButton.OK, MessageBoxImage.Information);
            }
            catch (Exception ex)
            {
                MessageBox.Show($"Failed to import mappings: {ex.Message}", "Error", MessageBoxButton.OK, MessageBoxImage.Error);
            }
        }
    }

    private void Export_Click(object sender, RoutedEventArgs e)
    {
        var dialog = new SaveFileDialog
        {
            Filter = "JSON files (*.json)|*.json|All files (*.*)|*.*",
            Title = "Export Mappings",
            FileName = "mashdeck-mappings.json"
        };

        if (dialog.ShowDialog() == true)
        {
            try
            {
                _mappingStore.ExportMappings(dialog.FileName);
                MessageBox.Show("Mappings exported successfully!", "Export", MessageBoxButton.OK, MessageBoxImage.Information);
            }
            catch (Exception ex)
            {
                MessageBox.Show($"Failed to export mappings: {ex.Message}", "Error", MessageBoxButton.OK, MessageBoxImage.Error);
            }
        }
    }

    private void ResetDefaults_Click(object sender, RoutedEventArgs e)
    {
        var result = MessageBox.Show(
            "Reset all mappings to default values?",
            "Reset Defaults",
            MessageBoxButton.YesNo,
            MessageBoxImage.Warning);

        if (result == MessageBoxResult.Yes)
        {
            _mappingStore.ResetToDefaults();
            RefreshList();
        }
    }

    private void Close_Click(object sender, RoutedEventArgs e)
    {
        Close();
    }

    private void RefreshList()
    {
        _viewModels.Clear();
        foreach (var input in ControlInputExtensions.All)
        {
            _viewModels.Add(new MappingViewModel(input, _mappingStore));
        }
        MappingsList.ItemsSource = null;
        MappingsList.ItemsSource = _viewModels;
    }
}

/// <summary>
/// Dialog for editing a keyboard combo.
/// </summary>
public class ComboEditorDialog : Window
{
    private readonly TextBox _keyTextBox;
    private readonly CheckBox _ctrlCheck;
    private readonly CheckBox _altCheck;
    private readonly CheckBox _shiftCheck;
    private readonly CheckBox _winCheck;

    public KeyCombo? Result { get; private set; }

    public ComboEditorDialog(KeyCombo? initial)
    {
        Title = "Edit Keyboard Shortcut";
        Width = 350;
        Height = 250;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        ResizeMode = ResizeMode.NoResize;

        var grid = new Grid { Margin = new Thickness(20) };
        grid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        grid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        grid.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
        grid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });

        // Key input
        var keyPanel = new StackPanel { Margin = new Thickness(0, 0, 0, 16) };
        keyPanel.Children.Add(new TextBlock { Text = "Key:", Margin = new Thickness(0, 0, 0, 4) });
        _keyTextBox = new TextBox { Text = initial?.Key ?? "", Padding = new Thickness(8, 4, 8, 4) };
        keyPanel.Children.Add(_keyTextBox);
        Grid.SetRow(keyPanel, 0);
        grid.Children.Add(keyPanel);

        // Modifiers
        var modPanel = new StackPanel { Margin = new Thickness(0, 0, 0, 16) };
        modPanel.Children.Add(new TextBlock { Text = "Modifiers:", Margin = new Thickness(0, 0, 0, 4) });

        var modGrid = new WrapPanel();
        _ctrlCheck = new CheckBox { Content = "Ctrl", IsChecked = initial?.Modifiers.HasFlag(KeyModifier.Control) ?? false, Margin = new Thickness(0, 0, 16, 0) };
        _altCheck = new CheckBox { Content = "Alt", IsChecked = initial?.Modifiers.HasFlag(KeyModifier.Alt) ?? false, Margin = new Thickness(0, 0, 16, 0) };
        _shiftCheck = new CheckBox { Content = "Shift", IsChecked = initial?.Modifiers.HasFlag(KeyModifier.Shift) ?? false, Margin = new Thickness(0, 0, 16, 0) };
        _winCheck = new CheckBox { Content = "Win", IsChecked = initial?.Modifiers.HasFlag(KeyModifier.Win) ?? false };

        modGrid.Children.Add(_ctrlCheck);
        modGrid.Children.Add(_altCheck);
        modGrid.Children.Add(_shiftCheck);
        modGrid.Children.Add(_winCheck);
        modPanel.Children.Add(modGrid);

        Grid.SetRow(modPanel, 1);
        grid.Children.Add(modPanel);

        // Buttons
        var buttonPanel = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right };
        var cancelBtn = new Button { Content = "Cancel", Padding = new Thickness(16, 8, 16, 8), Margin = new Thickness(0, 0, 8, 0) };
        cancelBtn.Click += (s, e) => { DialogResult = false; Close(); };

        var okBtn = new Button { Content = "OK", Padding = new Thickness(16, 8, 16, 8) };
        okBtn.Click += (s, e) =>
        {
            var key = _keyTextBox.Text.Trim();
            if (string.IsNullOrEmpty(key))
            {
                MessageBox.Show("Please enter a key.", "Error", MessageBoxButton.OK, MessageBoxImage.Warning);
                return;
            }

            var modifiers = KeyModifier.None;
            if (_ctrlCheck.IsChecked == true) modifiers |= KeyModifier.Control;
            if (_altCheck.IsChecked == true) modifiers |= KeyModifier.Alt;
            if (_shiftCheck.IsChecked == true) modifiers |= KeyModifier.Shift;
            if (_winCheck.IsChecked == true) modifiers |= KeyModifier.Win;

            Result = new KeyCombo(key, modifiers);
            DialogResult = true;
            Close();
        };

        buttonPanel.Children.Add(cancelBtn);
        buttonPanel.Children.Add(okBtn);
        Grid.SetRow(buttonPanel, 3);
        grid.Children.Add(buttonPanel);

        Content = grid;
    }
}
