# Controller Mapper

Minimal macOS tool that maps a Stadia controller to keyboard shortcuts.

## Mappings

- L2 -> Ctrl + Left (switch desktop left)
- R2 -> Ctrl + Right (switch desktop right)
- R1 -> Option + F1 (voice input shortcut)

## Build and Run

```sh
swift build
swift run controller-mapper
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

## Gamepad Polling

If input handlers stop firing, enable polling against the extended gamepad state:

```sh
swift run controller-mapper --poll-gamepad --debug
```


## CGS Window Cycling

When `--use-cgs` is enabled, L1 will attempt to cycle through all windows in the
current space using private APIs. It logs the window list when `--debug` is set.

## Notes

- You must grant Accessibility permissions for the terminal or the built binary to send keystrokes.
- If the controller does not show up, unplug/replug and re-run.
