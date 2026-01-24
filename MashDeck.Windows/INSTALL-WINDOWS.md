# Installing MashDeck on Windows

This guide walks you through installing MashDeck on Windows from scratch.

## Prerequisites

- Windows 10 or Windows 11
- An Xbox controller or compatible XInput gamepad

## Option 1: Download Pre-built Release (Easiest)

1. Go to the [Releases page](https://github.com/anthropics/mashdeck/releases)
2. Download `MashDeck-Windows.zip`
3. Extract the ZIP to a folder (e.g., `C:\Program Files\MashDeck`)
4. Double-click `MashDeck.exe` to run

That's it! A system tray icon will appear. Right-click it to access settings.

---

## Option 2: Build from Source

### Step 1: Install .NET 8 SDK

1. Go to https://dotnet.microsoft.com/download/dotnet/8.0
2. Download the **.NET 8 SDK** (not just Runtime)
3. Run the installer

Verify installation by opening PowerShell or Command Prompt:
```powershell
dotnet --version
```
Should show `8.0.x` or higher.

### Step 2: Download MashDeck

**Option A: Using Git**
```powershell
git clone https://github.com/anthropics/mashdeck.git
cd mashdeck\MashDeck.Windows
```

**Option B: Download ZIP**
1. Go to https://github.com/anthropics/mashdeck
2. Click "Code" → "Download ZIP"
3. Extract and navigate to `mashdeck-main\MashDeck.Windows`

### Step 3: Build the Project

Open PowerShell in the `MashDeck.Windows` folder and run:

```powershell
dotnet restore
dotnet build --configuration Release
```

### Step 4: Run MashDeck

```powershell
dotnet run --project MashDeck.Windows --configuration Release
```

Or navigate to the build output and run the exe:
```powershell
.\MashDeck.Windows\bin\Release\net8.0-windows\MashDeck.exe
```

---

## First-Time Setup

1. **Connect your controller** - Plug in an Xbox controller or compatible gamepad
2. **Launch MashDeck** - A controller icon appears in the system tray
3. **Configure mappings** - Right-click the tray icon → "Settings"

### Default Button Mappings

| Button | Action |
|--------|--------|
| LT (L2) | Switch to left virtual desktop |
| RT (R2) | Switch to right virtual desktop |
| LB (L1) | Ctrl+Shift+Tab |
| RB (R1) | Ctrl+Tab |
| X | Alt+Tab |
| Y | Alt+F1 |
| Start | Enter |
| Back/Select | Cycle windows |
| Dpad Up | Arrow Up |
| Dpad Down | Arrow Down |
| Right Stick Y | Scroll |

---

## Creating a Desktop Shortcut

1. Navigate to `MashDeck.Windows\bin\Release\net8.0-windows\`
2. Right-click `MashDeck.exe` → "Create shortcut"
3. Move the shortcut to your Desktop

## Start with Windows

1. Press `Win + R`, type `shell:startup`, press Enter
2. Copy your MashDeck shortcut into this folder

---

## Troubleshooting

### "Controller not detected"

1. Make sure your Xbox controller is connected
2. Open "Game Controllers" in Windows (`joy.cpl`) and verify it appears
3. Try unplugging and reconnecting the controller
4. For third-party controllers, install XInput drivers

### ".NET not found" or build errors

1. Make sure you installed the **.NET 8 SDK** (not just Runtime)
2. Run `dotnet --list-sdks` to verify
3. Restart your terminal after installation

### "Access denied" or keyboard injection not working

MashDeck needs to run with the same privilege level as the target application:
- If targeting admin apps, run MashDeck as Administrator
- Right-click MashDeck.exe → "Run as administrator"

### Virtual desktop switching not working

Windows virtual desktops require Windows 10/11. Make sure you have multiple desktops:
1. Press `Win + Tab`
2. Click "New desktop" at the top

### System tray icon not visible

1. Click the `^` arrow in the system tray to see hidden icons
2. Drag the MashDeck icon to the visible area
3. Or: Settings → Personalization → Taskbar → "Select which icons appear on the taskbar"

---

## Building a Standalone Executable

To create a single-file executable that doesn't require .NET installed:

```powershell
dotnet publish MashDeck.Windows -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true
```

The output will be in:
```
MashDeck.Windows\bin\Release\net8.0-windows\win-x64\publish\MashDeck.exe
```

This creates a larger (~60MB) but fully portable executable.

---

## Configuration

Settings are stored in:
```
%APPDATA%\MashDeck\mappings.json
%APPDATA%\MashDeck\radial.json
```

You can export/import configurations from the Settings window to share between computers.

---

## Quick Reference

| Action | How |
|--------|-----|
| Open settings | Right-click tray icon → Settings |
| Enable/Disable | Right-click tray icon → Enable |
| View logs | Right-click tray icon → Show Log |
| Quit | Right-click tray icon → Exit |
