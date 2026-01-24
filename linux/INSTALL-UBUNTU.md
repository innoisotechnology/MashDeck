# Installing MashDeck on Ubuntu

This guide walks you through installing MashDeck on Ubuntu from scratch.

## Step 1: Install System Dependencies

Open a terminal and run:

```bash
sudo apt update
sudo apt install -y git python3 python3-pip python3-venv \
    python3-gi python3-gi-cairo gir1.2-gtk-3.0 \
    gir1.2-appindicator3-0.1 xdotool wmctrl
```

## Step 2: Download MashDeck

Clone the repository:

```bash
git clone https://github.com/anthropics/mashdeck.git
cd mashdeck/linux
```

Or download and extract the ZIP from GitHub if you don't have git.

## Step 3: Set Up Gamepad Permissions

Add your user to the `input` group so you can access gamepad devices:

```bash
sudo usermod -aG input $USER
```

**Important:** Log out and log back in for this to take effect.

## Step 4: Set Up Keyboard Injection (uinput)

MashDeck needs to send keyboard events. Set up the uinput module:

```bash
# Load the uinput kernel module
sudo modprobe uinput

# Make it load automatically on boot
echo "uinput" | sudo tee /etc/modules-load.d/uinput.conf

# Allow your user to access uinput
echo 'KERNEL=="uinput", MODE="0660", GROUP="input"' | sudo tee /etc/udev/rules.d/99-uinput.rules

# Reload udev rules
sudo udevadm control --reload-rules
sudo udevadm trigger
```

## Step 5: Install Python Dependencies

Create a virtual environment and install dependencies:

```bash
cd ~/mashdeck/linux  # or wherever you cloned it

python3 -m venv venv
source venv/bin/activate

pip install --upgrade pip
pip install -r requirements.txt
pip install python-uinput
```

## Step 6: Run MashDeck

Make sure your gamepad is connected, then:

```bash
source venv/bin/activate  # if not already activated
python3 src/main.py
```

You should see:
```
MashDeck Linux v0.2.0
Starting controller mapper...
Found gamepad: Xbox Controller (/dev/input/event5)
Using uinput for keyboard injection
Mapped: A->None, B->None, L2->Workspace left, R2->Workspace right...
MashDeck is running. Press Ctrl+C to quit.
```

A system tray icon will appear. Right-click it to access settings.

## Step 7 (Optional): Create a Desktop Shortcut

To launch MashDeck from your application menu:

```bash
# Create launcher script
mkdir -p ~/.local/bin
cat > ~/.local/bin/mashdeck << 'EOF'
#!/bin/bash
cd ~/mashdeck/linux
source venv/bin/activate
python3 src/main.py "$@"
EOF
chmod +x ~/.local/bin/mashdeck

# Install desktop entry
cp mashdeck.desktop ~/.local/share/applications/
sed -i "s|Exec=mashdeck|Exec=$HOME/.local/bin/mashdeck|" ~/.local/share/applications/mashdeck.desktop
```

Now you can search for "MashDeck" in your application menu.

---

## Troubleshooting

### "No gamepads found"

1. Make sure your gamepad is connected
2. Check if it's detected: `ls /dev/input/event*`
3. Verify you're in the input group: `groups`
4. If not, run `sudo usermod -aG input $USER` and **log out/in**

### "Permission denied" on /dev/uinput

1. Make sure uinput module is loaded: `lsmod | grep uinput`
2. If not, run: `sudo modprobe uinput`
3. Check the udev rule exists: `cat /etc/udev/rules.d/99-uinput.rules`
4. Log out and back in after setting up permissions

### "evdev not found"

```bash
source venv/bin/activate
pip install evdev
```

### System tray icon not showing (GNOME)

Install the AppIndicator extension:

```bash
sudo apt install gnome-shell-extension-appindicator
```

Then log out/in or run `gnome-extensions enable appindicatorsupport@rgcjonas.gmail.com`

### Keyboard shortcuts not working

If uinput doesn't work, MashDeck falls back to xdotool (X11 only):

```bash
sudo apt install xdotool
```

For Wayland, you may need ydotool instead.

---

## Quick Reference

| Command | Description |
|---------|-------------|
| `python3 src/main.py` | Run MashDeck |
| `python3 src/main.py --debug` | Run with debug output |
| `python3 src/main.py --open-settings` | Open settings on startup |
| `python3 src/main.py --no-tray` | Run without system tray |

Config files are stored in `~/.config/mashdeck/`.
