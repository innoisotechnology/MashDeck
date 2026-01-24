"""
MashDeck Linux - Keyboard Injector
Injects keyboard events using uinput or xdotool fallback
"""

import subprocess
import os
from typing import List, Set, Optional
from models import KeyCombo, KeyModifier
import keycode_resolver


class KeyboardInjector:
    """Abstract base for keyboard injection."""

    def send_combo(self, combo: KeyCombo):
        """Send a key combination."""
        raise NotImplementedError

    def send_scroll(self, delta_y: int):
        """Send scroll event."""
        raise NotImplementedError


class UInputInjector(KeyboardInjector):
    """Inject keyboard events using python-uinput."""

    def __init__(self):
        try:
            import uinput
            self.uinput = uinput

            # Define all keys we might use
            events = []
            for code in keycode_resolver.KEY_CODES.values():
                events.append((uinput.EV_KEY, code))
            for code in keycode_resolver.MODIFIER_KEY_CODES.values():
                events.append((uinput.EV_KEY, code))

            # Add scroll events
            events.append((uinput.EV_REL, uinput.REL_WHEEL))

            self.device = uinput.Device(events)
            self.available = True
        except (ImportError, PermissionError, OSError) as e:
            print(f"uinput not available: {e}")
            self.available = False
            self.device = None

    def send_combo(self, combo: KeyCombo):
        """Send a key combination using uinput."""
        if not self.available or not self.device:
            return

        key_code = keycode_resolver.key_code(combo.key)
        if key_code is None:
            print(f"Unknown key: {combo.key}")
            return

        mod_codes = keycode_resolver.modifier_key_codes(combo.modifiers)

        # Press modifiers
        for code in mod_codes:
            self.device.emit((self.uinput.EV_KEY, code), 1, syn=False)

        # Press and release key
        self.device.emit((self.uinput.EV_KEY, key_code), 1, syn=False)
        self.device.syn()

        self.device.emit((self.uinput.EV_KEY, key_code), 0, syn=False)

        # Release modifiers (in reverse order)
        for code in reversed(mod_codes):
            self.device.emit((self.uinput.EV_KEY, code), 0, syn=False)

        self.device.syn()

    def send_scroll(self, delta_y: int):
        """Send scroll event using uinput."""
        if not self.available or not self.device:
            return

        # REL_WHEEL is vertical scrolling
        self.device.emit((self.uinput.EV_REL, self.uinput.REL_WHEEL), delta_y)


class XdotoolInjector(KeyboardInjector):
    """Inject keyboard events using xdotool (X11 fallback)."""

    def __init__(self):
        self.available = self._check_xdotool()

    def _check_xdotool(self) -> bool:
        """Check if xdotool is available."""
        try:
            result = subprocess.run(
                ["which", "xdotool"],
                capture_output=True,
                timeout=2
            )
            return result.returncode == 0
        except (subprocess.SubprocessError, FileNotFoundError):
            return False

    def _modifier_to_xdotool(self, mod: KeyModifier) -> str:
        """Convert KeyModifier to xdotool modifier name."""
        mapping = {
            KeyModifier.CTRL: "ctrl",
            KeyModifier.ALT: "alt",
            KeyModifier.SUPER: "super",
            KeyModifier.SHIFT: "shift",
        }
        return mapping[mod]

    def _key_to_xdotool(self, key: str) -> str:
        """Convert key name to xdotool key name."""
        mapping = {
            "Arrow Up": "Up",
            "Arrow Down": "Down",
            "Arrow Left": "Left",
            "Arrow Right": "Right",
            "Page Up": "Page_Up",
            "Page Down": "Page_Down",
            "Forward Delete": "Delete",
            "Delete": "BackSpace",
        }
        return mapping.get(key, key)

    def send_combo(self, combo: KeyCombo):
        """Send a key combination using xdotool."""
        if not self.available:
            return

        # Build the key sequence
        parts = []
        for mod in KeyModifier.display_order():
            if mod in combo.modifiers:
                parts.append(self._modifier_to_xdotool(mod))

        parts.append(self._key_to_xdotool(combo.key))
        key_sequence = "+".join(parts)

        try:
            subprocess.run(
                ["xdotool", "key", key_sequence],
                timeout=2,
                capture_output=True
            )
        except subprocess.SubprocessError as e:
            print(f"xdotool error: {e}")

    def send_scroll(self, delta_y: int):
        """Send scroll event using xdotool."""
        if not self.available:
            return

        # xdotool uses button 4 for scroll up, button 5 for scroll down
        if delta_y > 0:
            button = "4"  # Scroll up
        else:
            button = "5"  # Scroll down

        clicks = abs(delta_y) // 3  # Scale down the scroll amount
        if clicks == 0:
            clicks = 1

        try:
            for _ in range(clicks):
                subprocess.run(
                    ["xdotool", "click", button],
                    timeout=2,
                    capture_output=True
                )
        except subprocess.SubprocessError as e:
            print(f"xdotool scroll error: {e}")


class YdotoolInjector(KeyboardInjector):
    """Inject keyboard events using ydotool (Wayland)."""

    def __init__(self):
        self.available = self._check_ydotool()

    def _check_ydotool(self) -> bool:
        """Check if ydotool is available."""
        try:
            result = subprocess.run(
                ["which", "ydotool"],
                capture_output=True,
                timeout=2
            )
            return result.returncode == 0
        except (subprocess.SubprocessError, FileNotFoundError):
            return False

    def send_combo(self, combo: KeyCombo):
        """Send a key combination using ydotool."""
        if not self.available:
            return

        key_code = keycode_resolver.key_code(combo.key)
        if key_code is None:
            print(f"Unknown key: {combo.key}")
            return

        mod_codes = keycode_resolver.modifier_key_codes(combo.modifiers)

        # Build key sequence for ydotool
        # Format: key code:1 (press) or code:0 (release)
        sequence = []

        # Press modifiers
        for code in mod_codes:
            sequence.append(f"{code}:1")

        # Press and release main key
        sequence.append(f"{key_code}:1")
        sequence.append(f"{key_code}:0")

        # Release modifiers
        for code in reversed(mod_codes):
            sequence.append(f"{code}:0")

        try:
            subprocess.run(
                ["ydotool", "key"] + sequence,
                timeout=2,
                capture_output=True
            )
        except subprocess.SubprocessError as e:
            print(f"ydotool error: {e}")

    def send_scroll(self, delta_y: int):
        """Send scroll event using ydotool."""
        if not self.available:
            return

        try:
            # ydotool mousemove --wheel takes negative for up, positive for down
            subprocess.run(
                ["ydotool", "mousemove", "--wheel", "--", str(-delta_y)],
                timeout=2,
                capture_output=True
            )
        except subprocess.SubprocessError as e:
            print(f"ydotool scroll error: {e}")


def create_injector() -> KeyboardInjector:
    """Create the best available keyboard injector."""
    # Try uinput first (works on both X11 and Wayland)
    injector = UInputInjector()
    if injector.available:
        print("Using uinput for keyboard injection")
        return injector

    # Check if we're on Wayland
    if os.environ.get("WAYLAND_DISPLAY"):
        injector = YdotoolInjector()
        if injector.available:
            print("Using ydotool for keyboard injection (Wayland)")
            return injector

    # Fall back to xdotool (X11 only)
    injector = XdotoolInjector()
    if injector.available:
        print("Using xdotool for keyboard injection (X11)")
        return injector

    print("WARNING: No keyboard injection method available!")
    print("Install one of: python-uinput, xdotool (X11), or ydotool (Wayland)")
    return XdotoolInjector()  # Return non-functional injector
