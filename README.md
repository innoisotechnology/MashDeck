# MashDeck

Menu bar macOS tool that maps a controller to keyboard shortcuts and system actions.

## Default Mappings

- L2 -> Ctrl + Left (switch desktop left)
- R2 -> Ctrl + Right (switch desktop right)
- L1 -> Ctrl + Shift + Tab
- R1 -> Ctrl + Tab
- X -> Cmd + Tab
- Y -> Option + F1 (voice input shortcut)
- Start -> Return
- Select -> Window cycle (CGS or Ctrl + F4)
- Dpad Up -> Arrow Up (on release)
- Dpad Down -> Arrow Down (on release)
- Dpad Left -> Arrow Left (on release)
- Dpad Right -> Arrow Right (on release)
- Right Stick Y -> Scroll (variable speed)

Mappings are configurable from the menu bar: "Configure Mappings..."

## Off-the-Shelf Profiles

MashDeck includes built-in profiles that can be applied from the menu bar app
under "Profiles" or from the CLI:

```sh
controller-mapper config profiles
controller-mapper config profile codex
controller-mapper config profile mouse
```

### Codex

The Codex profile maps a controller to the default Codex desktop shortcuts:

Direct controller mappings:

- A -> Cmd + K (command menu)
- B -> Cmd + B (toggle sidebar)
- X -> Cmd + J (toggle terminal)
- Y -> F20 (dictation)
- L2 / R2 -> Cmd + [ / Cmd + ] (navigate back/forward)
- L1 / R1 -> Cmd + Shift + [ / Cmd + Shift + ] (previous/next thread)
- L3 -> Radial Menu
- R3 -> Switch between Codex and Mouse Mode
- Start -> Return (submit/send)
- Select -> Hot Commands menu with the full Codex shortcut set
- Dpad Up / Down -> Cmd + G / Cmd + F (search threads / find in thread)
- Dpad Left -> Cmd + Option + B (toggle diff panel)
- Dpad Right -> Ctrl + L (clear terminal)
- Left Stick Y / Right Stick Y -> Scroll

Radial menu slots:

- North -> Cmd + K (command menu)
- North East -> Cmd + N (new thread)
- East -> Cmd + G (search threads)
- South East -> Cmd + F (find in thread)
- South -> Cmd + J (toggle terminal)
- South West -> Cmd + Option + B (toggle diff panel)
- West -> Cmd + B (toggle sidebar)
- North West -> F20 (dictation)

### Mouse Mode

Mouse Mode turns either thumbstick into a variable-speed pointer control:

- Left Stick / Right Stick -> Move pointer
- L2 -> Primary mouse button
- R2 -> Secondary mouse button
- R3 -> Switch between Mouse Mode and Codex
- Select / Options -> Cycle sensitivity: Low, Normal, Fast, Turbo

The trigger mappings hold the corresponding mouse button until the trigger is
released, so they support both normal clicks and click-dragging.
Mouse Mode starts at Fast sensitivity, which is substantially quicker than the
original pointer speed. The sensitivity selection is remembered across launches.

## Radial Menu (Eight Directions)

Assign the "Radial Menu" action to any controller input to open the 8-way radial menu.
Use the left stick to select a direction, press A to confirm, and B to cancel.

## INMO Touchpad HID Input

MashDeck's generic HID mapper converts configured raw HID report bits into the
same inputs used by game-controller mappings. Device definitions are JSON files
loaded from:

`~/Library/Application Support/MashDeck/HID Devices/`

The active INMO Touchpad configuration matches VID 9354 / PID 33361. Its native
pointer report is left untouched so the touchpad remains a normal macOS
pointing device. Its physical controls feed the existing controller mapping
profile:

- Volume Down -> Previous Thread (Cmd+Shift+[)
- Volume Up -> Next Thread (Cmd+Shift+])
- Home/button 2 -> Start
- Function + Camera (Power + Play/Pause HID reports) -> Y

MashDeck reads the INMO raw HID reports and uses its existing Input Monitoring
and Accessibility permissions to consume the corresponding volume, media,
power, and secondary-click events while preserving the touch surface.

The JSON format is documented by `docs/hid-device-config.schema.json`. Add or
edit files in the HID Devices directory and restart MashDeck; no app rebuild is
required. These local device definitions are not stored in the repository.

## Build and Run

```sh
swift build
swift run controller-mapper
```

To build the app bundle and install to /Applications:

```sh
./scripts/build-app.sh
```

Installed builds must use a certificate-backed signing identity because macOS
binds Accessibility and Input Monitoring grants to the app's designated code
requirement. The build script automatically uses an available Apple Development
or Developer ID Application identity and refuses to install with an ad-hoc
CDHash-only signature.

## Release

MashDeck publishes versioned macOS releases (DMG + ZIP) via GitHub Actions.

Release artifacts require a `Developer ID Application` certificate. Configure
these GitHub Actions secrets before tagging a release:

- `MASHDECK_CERTIFICATE_P12`: base64-encoded Developer ID `.p12`
- `MASHDECK_CERTIFICATE_PASSWORD`: password for that `.p12`
- `MASHDECK_KEYCHAIN_PASSWORD`: temporary CI keychain password

The workflow imports the certificate into an ephemeral keychain and the release
build fails instead of publishing an ad-hoc app whose permissions would be lost
after an update.

1. Update `VERSION`.
2. Create and push a tag (format `vX.Y.Z`), for example:

```sh
git tag v0.2.0
git push origin v0.2.0
```

The GitHub Actions workflow builds the app and attaches the artifacts to a
GitHub Release for that tag. To build release artifacts locally:

```sh
./scripts/build-release.sh 0.2.0
```

## Update via CLI

MashDeck includes a CLI updater that pulls the latest GitHub release asset and
installs the app bundle.

```sh
controller-mapper update
```

Options:

```sh
controller-mapper update --repo innoisotechnology/MashDeck
controller-mapper update --pattern "MashDeck-*.zip"
controller-mapper update --no-install
controller-mapper update --no-quit
```

## Yabai Space Switching (Optional)

If system-level space switching does not work via keyboard shortcuts, you can use
yabai to switch spaces instead.

Install yabai (open source):

```sh
brew tap koekeishiya/formulae
brew install yabai
```

Then run:

```sh
swift run controller-mapper --use-yabai
```

You may need to grant Accessibility permissions to yabai and the terminal. If
yabai reports permission issues, follow its setup guide to enable scripting
addition for space switching.

## CGS Space Switching (Private API)

If you want to test a private SkyLight (CGS) API approach instead of yabai, use:

```sh
swift run controller-mapper --use-cgs
```

To filter to normal desktop spaces only:

```sh
swift run controller-mapper --use-cgs --cgs-desktops-only
```

This uses undocumented system APIs and may break with macOS updates.

## Private API Notice

MashDeck optionally uses private CGS/SkyLight APIs for space switching and window
cycling when `--use-cgs` is enabled. These calls are undocumented by Apple and
may break across macOS versions. The default behavior falls back to keyboard
shortcuts if CGS is unavailable.

## Gamepad Polling

If input handlers stop firing, enable polling against the extended gamepad state:

```sh
swift run controller-mapper --poll-gamepad --debug
```


## CGS Window Cycling

When `--use-cgs` is enabled, L1 will attempt to cycle through all windows in the
current space using private APIs. It logs the window list when `--debug` is set.

## Known Bugs

- macOS fullscreen apps and MashDeck don’t always play nicely; space switching can be finicky when apps are in fullscreen.

## Notes

- You must grant Accessibility permissions for the terminal or the built binary to send keystrokes.
- If the controller does not show up, unplug/replug and re-run.
