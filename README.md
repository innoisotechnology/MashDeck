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

## Radial Menu (Eight Directions)

Assign the "Radial Menu" action to any controller input to open the 8-way radial menu.
Use the left stick to select a direction, press A to confirm, and B to cancel.

## Build and Run

```sh
swift build
swift run controller-mapper
```

To build the app bundle and install to /Applications:

```sh
./scripts/build-app.sh
```

## Release

MashDeck publishes versioned macOS releases (DMG + ZIP) via GitHub Actions.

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
