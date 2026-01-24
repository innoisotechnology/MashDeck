"""
MashDeck Linux - Gamepad Input Handler
Uses evdev to read gamepad input
"""

import os
import threading
from typing import Callable, Optional, List, Dict, Any
from dataclasses import dataclass


@dataclass
class GamepadState:
    """Current state of gamepad inputs."""
    # Face buttons
    a_pressed: bool = False
    b_pressed: bool = False
    x_pressed: bool = False
    y_pressed: bool = False

    # Shoulder buttons
    l1_pressed: bool = False
    r1_pressed: bool = False

    # Triggers (0.0 to 1.0)
    l2_value: float = 0.0
    r2_value: float = 0.0

    # Stick buttons
    l3_pressed: bool = False
    r3_pressed: bool = False

    # Menu buttons
    start_pressed: bool = False
    select_pressed: bool = False

    # D-pad
    dpad_up_pressed: bool = False
    dpad_down_pressed: bool = False
    dpad_left_pressed: bool = False
    dpad_right_pressed: bool = False

    # Analog sticks (-1.0 to 1.0)
    left_stick_x: float = 0.0
    left_stick_y: float = 0.0
    right_stick_x: float = 0.0
    right_stick_y: float = 0.0


class GamepadHandler:
    """Handles gamepad input using evdev."""

    def __init__(self):
        self.devices: List[Any] = []
        self.state = GamepadState()
        self._running = False
        self._thread: Optional[threading.Thread] = None
        self._callbacks: Dict[str, Callable] = {}

        # Button mapping for common controllers
        # These may need adjustment for different controller types
        self._button_map = {
            # Xbox-style mapping (most common on Linux)
            304: "a",      # BTN_SOUTH / A
            305: "b",      # BTN_EAST / B
            307: "x",      # BTN_NORTH / X
            308: "y",      # BTN_WEST / Y
            310: "l1",     # BTN_TL / LB
            311: "r1",     # BTN_TR / RB
            314: "select", # BTN_SELECT
            315: "start",  # BTN_START
            317: "l3",     # BTN_THUMBL
            318: "r3",     # BTN_THUMBR

            # Alternative mappings (DualShock style)
            544: "dpad_up",
            545: "dpad_down",
            546: "dpad_left",
            547: "dpad_right",
        }

        # Axis mapping
        self._axis_map = {
            0: "left_x",   # ABS_X
            1: "left_y",   # ABS_Y
            2: "l2",       # ABS_Z (L2 trigger)
            3: "right_x",  # ABS_RX
            4: "right_y",  # ABS_RY
            5: "r2",       # ABS_RZ (R2 trigger)
            16: "dpad_x",  # ABS_HAT0X
            17: "dpad_y",  # ABS_HAT0Y
        }

    def on(self, event: str, callback: Callable):
        """Register a callback for an event."""
        self._callbacks[event] = callback

    def _emit(self, event: str, *args):
        """Emit an event to registered callbacks."""
        if event in self._callbacks:
            try:
                self._callbacks[event](*args)
            except Exception as e:
                print(f"Callback error for {event}: {e}")

    def find_gamepads(self) -> List[str]:
        """Find available gamepad devices."""
        try:
            import evdev
        except ImportError:
            print("evdev not installed. Run: pip install evdev")
            return []

        gamepads = []
        for path in evdev.list_devices():
            try:
                device = evdev.InputDevice(path)
                caps = device.capabilities()

                # Check for gamepad characteristics
                # EV_KEY (1) and EV_ABS (3) are typical for gamepads
                has_keys = 1 in caps
                has_abs = 3 in caps

                if has_keys and has_abs:
                    # Check for typical gamepad buttons
                    keys = caps.get(1, [])
                    # BTN_GAMEPAD range is 0x130-0x13f (304-319)
                    has_gamepad_buttons = any(304 <= k <= 319 for k in keys)

                    if has_gamepad_buttons:
                        gamepads.append(path)
                        print(f"Found gamepad: {device.name} ({path})")

            except (PermissionError, OSError) as e:
                print(f"Cannot access {path}: {e}")

        return gamepads

    def start(self):
        """Start listening for gamepad events."""
        try:
            import evdev
        except ImportError:
            print("evdev not installed")
            return False

        paths = self.find_gamepads()
        if not paths:
            print("No gamepads found")
            return False

        self.devices = []
        for path in paths:
            try:
                device = evdev.InputDevice(path)
                self.devices.append(device)
            except (PermissionError, OSError) as e:
                print(f"Cannot open {path}: {e}")

        if not self.devices:
            print("Could not open any gamepad devices")
            return False

        self._running = True
        self._thread = threading.Thread(target=self._event_loop, daemon=True)
        self._thread.start()
        self._emit("connected", self.devices)
        return True

    def stop(self):
        """Stop listening for gamepad events."""
        self._running = False
        for device in self.devices:
            try:
                device.close()
            except Exception:
                pass
        self.devices = []

    def _event_loop(self):
        """Main event loop for reading gamepad input."""
        import evdev
        import select

        while self._running:
            if not self.devices:
                break

            # Use select to wait for events from any device
            r, _, _ = select.select(self.devices, [], [], 0.1)

            for device in r:
                try:
                    for event in device.read():
                        self._handle_event(event)
                except OSError:
                    # Device disconnected
                    print(f"Device disconnected: {device.path}")
                    self.devices.remove(device)
                    self._emit("disconnected", device)

    def _handle_event(self, event):
        """Handle a single input event."""
        import evdev

        if event.type == evdev.ecodes.EV_KEY:
            self._handle_button(event.code, event.value)
        elif event.type == evdev.ecodes.EV_ABS:
            self._handle_axis(event.code, event.value)

    def _handle_button(self, code: int, value: int):
        """Handle a button press/release event."""
        pressed = value == 1
        button = self._button_map.get(code)

        if not button:
            return

        old_state = getattr(self.state, f"{button}_pressed", None)

        if button == "a":
            self.state.a_pressed = pressed
        elif button == "b":
            self.state.b_pressed = pressed
        elif button == "x":
            self.state.x_pressed = pressed
        elif button == "y":
            self.state.y_pressed = pressed
        elif button == "l1":
            self.state.l1_pressed = pressed
        elif button == "r1":
            self.state.r1_pressed = pressed
        elif button == "l3":
            self.state.l3_pressed = pressed
        elif button == "r3":
            self.state.r3_pressed = pressed
        elif button == "start":
            self.state.start_pressed = pressed
        elif button == "select":
            self.state.select_pressed = pressed
        elif button == "dpad_up":
            self.state.dpad_up_pressed = pressed
        elif button == "dpad_down":
            self.state.dpad_down_pressed = pressed
        elif button == "dpad_left":
            self.state.dpad_left_pressed = pressed
        elif button == "dpad_right":
            self.state.dpad_right_pressed = pressed

        if old_state != pressed:
            self._emit("button", button, pressed)

    def _handle_axis(self, code: int, value: int):
        """Handle an analog axis event."""
        axis = self._axis_map.get(code)
        if not axis:
            return

        # Get axis info from first device for normalization
        if self.devices:
            try:
                import evdev
                absinfo = self.devices[0].absinfo(code)
                if absinfo:
                    # Normalize to -1.0 to 1.0 range (or 0.0 to 1.0 for triggers)
                    min_val = absinfo.min
                    max_val = absinfo.max

                    if axis in ("l2", "r2"):
                        # Triggers: 0 to 1
                        normalized = (value - min_val) / (max_val - min_val)
                    else:
                        # Sticks: -1 to 1
                        center = (max_val + min_val) / 2
                        half_range = (max_val - min_val) / 2
                        normalized = (value - center) / half_range
                else:
                    normalized = value / 32767.0  # Fallback
            except Exception:
                normalized = value / 32767.0
        else:
            normalized = value / 32767.0

        if axis == "left_x":
            self.state.left_stick_x = normalized
        elif axis == "left_y":
            self.state.left_stick_y = -normalized  # Invert Y
        elif axis == "right_x":
            self.state.right_stick_x = normalized
        elif axis == "right_y":
            self.state.right_stick_y = -normalized  # Invert Y
        elif axis == "l2":
            old = self.state.l2_value
            self.state.l2_value = normalized
            self._emit("trigger", "l2", normalized, normalized > 0.5 and old <= 0.5)
        elif axis == "r2":
            old = self.state.r2_value
            self.state.r2_value = normalized
            self._emit("trigger", "r2", normalized, normalized > 0.5 and old <= 0.5)
        elif axis == "dpad_x":
            # D-pad as axis (hat switch)
            self.state.dpad_left_pressed = value < 0
            self.state.dpad_right_pressed = value > 0
            if value < 0:
                self._emit("button", "dpad_left", True)
            elif value > 0:
                self._emit("button", "dpad_right", True)
            else:
                self._emit("button", "dpad_left", False)
                self._emit("button", "dpad_right", False)
        elif axis == "dpad_y":
            self.state.dpad_up_pressed = value < 0
            self.state.dpad_down_pressed = value > 0
            if value < 0:
                self._emit("button", "dpad_up", True)
            elif value > 0:
                self._emit("button", "dpad_down", True)
            else:
                self._emit("button", "dpad_up", False)
                self._emit("button", "dpad_down", False)

        if axis in ("left_x", "left_y"):
            self._emit("stick", "left", self.state.left_stick_x, self.state.left_stick_y)
        elif axis in ("right_x", "right_y"):
            self._emit("stick", "right", self.state.right_stick_x, self.state.right_stick_y)
