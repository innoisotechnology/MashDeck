# MashDeck Linux

Map gamepad inputs to keyboard shortcuts and system actions on Linux.

## Features

- **Controller-to-Keyboard Mapping**: Map all gamepad buttons (D-pad, triggers, shoulders, face buttons, sticks) to customizable keyboard shortcuts
- **System Integration**: Workspace switching, window cycling, and scrolling
- **Radial Menu**: 8-direction radial menu for quick action access via left stick
- **System Tray**: Runs as a system tray application with quick settings access
- **Configuration UI**: GTK3-based settings window for easy mapping configuration
- **Import/Export**: Share configurations between installations

## Requirements

### System Requirements

- Linux with kernel 4.0+ (for evdev/uinput support)
- X11 or Wayland display server
- GTK3 runtime libraries
- Python 3.9+

### Dependencies

```bash
# Debian/Ubuntu
sudo apt install python3-gi python3-gi-cairo gir1.2-gtk-3.0 gir1.2-appindicator3-0.1

# Fedora
sudo dnf install python3-gobject gtk3 libappindicator-gtk3

# Arch Linux
sudo pacman -S python-gobject gtk3 libappindicator-gtk3
```

### Gamepad Permissions

To access gamepad devices without root, add your user to the `input` group:

```bash
sudo usermod -aG input $USER
```

Then log out and back in for the change to take effect.

### Keyboard Injection

For keyboard injection, you need one of:

1. **uinput (recommended)**: Requires `python-uinput` and uinput module
   ```bash
   # Load uinput module
   sudo modprobe uinput

   # Make it load on boot
   echo "uinput" | sudo tee /etc/modules-load.d/uinput.conf

   # Add udev rule for user access
   echo 'KERNEL=="uinput", MODE="0660", GROUP="input"' | sudo tee /etc/udev/rules.d/99-uinput.rules
   sudo udevadm control --reload-rules
   ```

2. **xdotool (X11 only)**:
   ```bash
   sudo apt install xdotool  # Debian/Ubuntu
   sudo dnf install xdotool  # Fedora
   ```

3. **ydotool (Wayland)**:
   ```bash
   # Build from source or install from AUR (Arch)
   yay -S ydotool
   ```

## Installation

### From Source

```bash
cd linux

# Create virtual environment (optional)
python3 -m venv venv
source venv/bin/activate

# Install dependencies
pip install -r requirements.txt

# Install MashDeck
pip install -e .
```

### Run Without Installing

```bash
cd linux/src
python3 main.py
```

## Usage

### Start MashDeck

```bash
mashdeck
```

Or with options:

```bash
mashdeck --debug              # Enable debug output
mashdeck --no-tray            # Run without system tray
mashdeck --open-settings      # Open settings on startup
mashdeck --config-dir ~/.config/mashdeck-custom  # Custom config directory
```

### Configuration

Configuration files are stored in `~/.config/mashdeck/`:

- `mappings.json` - Button-to-action mappings
- `radial.json` - Radial menu configuration

### Key Combo Format

Key combos use a compact format:

- `C` = Ctrl, `O` = Alt, `M` = Super (Meta), `S` = Shift
- Format: `MODIFIERS:KEY` (e.g., `C-S:Tab` = Ctrl+Shift+Tab)

Examples:
- `Tab` - Just Tab
- `C:Tab` - Ctrl+Tab
- `M:Tab` - Super+Tab (like Alt+Tab on macOS)
- `C-S:Tab` - Ctrl+Shift+Tab
- `O:F1` - Alt+F1

### Default Mappings

| Button | Action |
|--------|--------|
| L2 | Workspace Left |
| R2 | Workspace Right |
| L1 | Ctrl+Shift+Tab |
| R1 | Ctrl+Tab |
| X | Super+Tab |
| Y | Alt+F1 |
| Start | Return |
| Select | Window Cycle |
| Dpad Up | Arrow Up |
| Dpad Down | Arrow Down |
| Right Stick Y | Scroll |

## Troubleshooting

### "No gamepads found"

1. Make sure your gamepad is connected
2. Check `ls /dev/input/event*` to see input devices
3. Add yourself to the `input` group: `sudo usermod -aG input $USER`
4. Log out and back in

### "evdev not installed"

```bash
pip install evdev
```

### "Cannot access /dev/uinput"

1. Load the uinput module: `sudo modprobe uinput`
2. Add udev rules for user access (see Keyboard Injection section)

### Keyboard shortcuts not working

1. Try installing xdotool: `sudo apt install xdotool`
2. For Wayland, install ydotool
3. Check if you have the required permissions

### System tray icon not showing

1. Install pystray: `pip install pystray`
2. For GNOME, you may need the AppIndicator extension
3. For GNOME Shell, install `gnome-shell-extension-appindicator`

## Architecture

```
linux/
├── src/
│   ├── main.py              # Entry point
│   ├── models.py            # Data models (shared with macOS)
│   ├── config_store.py      # Configuration persistence
│   ├── keycode_resolver.py  # Linux keycode mapping
│   ├── keyboard_injector.py # Keyboard event injection
│   ├── gamepad_input.py     # Gamepad input handling
│   ├── window_manager.py    # Window manager integration
│   ├── controller_mapper.py # Core mapping logic
│   ├── tray_icon.py         # System tray
│   ├── config_window.py     # Settings UI
│   └── radial_menu_window.py# Radial menu overlay
├── requirements.txt
├── setup.py
└── README.md
```

## License

MIT License - Copyright 2026 Innoiso Technology

## See Also

- [MashDeck for macOS](../) - The original macOS version
