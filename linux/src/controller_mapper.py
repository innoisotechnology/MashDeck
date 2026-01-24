"""
MashDeck Linux - Controller Mapper
Main application logic for mapping gamepad inputs to actions
"""

import subprocess
import threading
from typing import Optional, Callable, List, Dict, Any
from models import (
    ControlInput, MappingAction, ActionType, KeyCombo, KeyModifier,
    RadialDirection
)
from config_store import MappingStore, RadialMenuStore
from gamepad_input import GamepadHandler
from keyboard_injector import KeyboardInjector, create_injector
from window_manager import WindowManager, create_window_manager

# Try to import GTK for radial menu
try:
    import gi
    gi.require_version("Gtk", "3.0")
    from gi.repository import GLib
    from radial_menu_window import RadialMenuController
    HAS_GTK = True
except ImportError:
    HAS_GTK = False
    RadialMenuController = None


class ControllerMapper:
    """Maps gamepad inputs to keyboard shortcuts and system actions."""

    def __init__(
        self,
        mapping_store: MappingStore,
        radial_store: RadialMenuStore,
        debug: bool = False
    ):
        self.mapping_store = mapping_store
        self.radial_store = radial_store
        self.debug = debug

        # Create subsystems
        self.gamepad = GamepadHandler()
        self.keyboard = create_injector()
        self.window_manager = create_window_manager(self.keyboard)

        # Radial menu controller (GTK-based visual menu)
        self.radial_controller: Optional[RadialMenuController] = None
        if HAS_GTK:
            self.radial_controller = RadialMenuController(radial_store)

        # State
        self.is_enabled = True
        self.radial_menu_visible = False
        self.selected_direction: Optional[RadialDirection] = None

        # Trigger thresholds
        self.trigger_press_threshold = 0.75
        self.trigger_release_threshold = 0.45
        self.scroll_deadzone = 0.2
        self.scroll_max_step = 30
        self.radial_deadzone = 0.35

        # Button state tracking
        self._button_states: Dict[str, bool] = {}
        self._trigger_states: Dict[str, bool] = {"l2": False, "r2": False}

        # Callbacks
        self.on_enabled_changed: Optional[Callable[[bool], None]] = None
        self.on_controllers_changed: Optional[Callable[[List[Any]], None]] = None
        self.on_radial_menu_changed: Optional[Callable[[bool, Optional[RadialDirection]], None]] = None

        # Set up gamepad callbacks
        self._setup_gamepad_callbacks()

    def _setup_gamepad_callbacks(self):
        """Set up callbacks for gamepad events."""
        self.gamepad.on("connected", self._on_connected)
        self.gamepad.on("disconnected", self._on_disconnected)
        self.gamepad.on("button", self._on_button)
        self.gamepad.on("trigger", self._on_trigger)
        self.gamepad.on("stick", self._on_stick)

    def _on_connected(self, devices: List[Any]):
        """Handle gamepad connection."""
        if self.debug:
            print(f"Controllers connected: {len(devices)}")
        if self.on_controllers_changed:
            self.on_controllers_changed(devices)

    def _on_disconnected(self, device: Any):
        """Handle gamepad disconnection."""
        if self.debug:
            print(f"Controller disconnected: {device.path if hasattr(device, 'path') else device}")
        if self.on_controllers_changed:
            self.on_controllers_changed(self.gamepad.devices)

    def _on_button(self, button: str, pressed: bool):
        """Handle button press/release."""
        # Map gamepad button names to ControlInput
        button_mapping = {
            "a": ControlInput.A,
            "b": ControlInput.B,
            "x": ControlInput.X,
            "y": ControlInput.Y,
            "l1": ControlInput.L1,
            "r1": ControlInput.R1,
            "l3": ControlInput.L3,
            "r3": ControlInput.R3,
            "start": ControlInput.START,
            "select": ControlInput.SELECT,
            "dpad_up": ControlInput.DPAD_UP,
            "dpad_down": ControlInput.DPAD_DOWN,
        }

        control_input = button_mapping.get(button)
        if not control_input:
            return

        # Handle radial menu interactions
        if self.radial_menu_visible:
            if button == "a" and not pressed and self._button_states.get("a", False):
                self._confirm_radial_selection()
                self._button_states["a"] = False
                return
            elif button == "b" and not pressed and self._button_states.get("b", False):
                self._cancel_radial_menu()
                self._button_states["b"] = False
                return

        if pressed:
            self._button_states[button] = True
            return

        # Button release - check if we should trigger action
        if not self._button_states.get(button, False):
            return

        self._button_states[button] = False

        # Check if we should handle this input
        if not self._should_handle_input(control_input):
            return

        action = self.mapping_store.action(control_input)
        self._perform_action(action, control_input.label)

    def _on_trigger(self, trigger: str, value: float, just_pressed: bool):
        """Handle trigger input."""
        control_input = ControlInput.L2 if trigger == "l2" else ControlInput.R2

        was_pressed = self._trigger_states.get(trigger, False)

        if value > self.trigger_press_threshold and not was_pressed:
            self._trigger_states[trigger] = True
            if self._should_handle_input(control_input):
                action = self.mapping_store.action(control_input)
                self._perform_action(action, control_input.label)
        elif value < self.trigger_release_threshold:
            self._trigger_states[trigger] = False

    def _on_stick(self, stick: str, x: float, y: float):
        """Handle analog stick input."""
        if stick == "left" and self.radial_menu_visible:
            self._update_radial_direction(x, y)
        elif stick == "right":
            # Handle scroll
            if abs(y) > self.scroll_deadzone:
                action = self.mapping_store.action(ControlInput.RIGHT_STICK_Y)
                if action.action_type == ActionType.SCROLL_Y:
                    scaled = int(y * self.scroll_max_step)
                    if scaled != 0:
                        self.keyboard.send_scroll(scaled)

    def _should_handle_input(self, input_: ControlInput) -> bool:
        """Check if an input should be handled."""
        if self.radial_menu_visible:
            action = self.mapping_store.action(input_)
            return action.action_type == ActionType.RADIAL_MENU

        if self.is_enabled:
            return True

        # When disabled, only allow toggle_enabled action
        action = self.mapping_store.action(input_)
        return action.action_type == ActionType.TOGGLE_ENABLED

    def _perform_action(self, action: MappingAction, label: str):
        """Execute a mapping action."""
        if self.debug:
            print(f"Action: {label} -> {action.label} (enabled={self.is_enabled})")

        if action.action_type == ActionType.COMBO and action.combo:
            self.keyboard.send_combo(action.combo)

        elif action.action_type == ActionType.WORKSPACE_LEFT:
            if not self.window_manager.switch_workspace("prev"):
                # Fallback to Ctrl+Left
                fallback = KeyCombo("Arrow Left", {KeyModifier.CTRL})
                self.keyboard.send_combo(fallback)

        elif action.action_type == ActionType.WORKSPACE_RIGHT:
            if not self.window_manager.switch_workspace("next"):
                # Fallback to Ctrl+Right
                fallback = KeyCombo("Arrow Right", {KeyModifier.CTRL})
                self.keyboard.send_combo(fallback)

        elif action.action_type == ActionType.WINDOW_CYCLE:
            if not self.window_manager.cycle_windows():
                # Fallback to Alt+Tab
                fallback = KeyCombo("Tab", {KeyModifier.ALT})
                self.keyboard.send_combo(fallback)

        elif action.action_type == ActionType.TOGGLE_ENABLED:
            self.set_enabled(not self.is_enabled)

        elif action.action_type == ActionType.RADIAL_MENU:
            self._toggle_radial_menu()

        elif action.action_type == ActionType.COMMAND and action.command:
            self._run_command(action.command)

        elif action.action_type == ActionType.SCROLL_Y:
            # Handled in _on_stick
            pass

    def _run_command(self, command: str):
        """Execute a shell command."""
        trimmed = command.strip()
        if not trimmed:
            return

        try:
            subprocess.Popen(
                ["/bin/bash", "-c", trimmed],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True
            )
        except Exception as e:
            if self.debug:
                print(f"Command failed: {e}")

    def _toggle_radial_menu(self):
        """Toggle the radial menu visibility."""
        self.radial_menu_visible = not self.radial_menu_visible
        if not self.radial_menu_visible:
            self.selected_direction = None

        # Show/hide GTK radial menu
        if self.radial_controller and HAS_GTK:
            def update_menu():
                if self.radial_menu_visible:
                    self.radial_controller.show()
                else:
                    self.radial_controller.hide()
                return False
            GLib.idle_add(update_menu)

        if self.on_radial_menu_changed:
            self.on_radial_menu_changed(self.radial_menu_visible, self.selected_direction)

    def _update_radial_direction(self, x: float, y: float):
        """Update the selected radial direction based on stick input."""
        import math
        magnitude = math.hypot(x, y)
        if magnitude < self.radial_deadzone:
            return

        direction = RadialDirection.from_coordinates(x, y)
        if direction != self.selected_direction:
            self.selected_direction = direction

            # Update GTK radial menu
            if self.radial_controller and HAS_GTK:
                def update_direction():
                    self.radial_controller.update_direction(x, y, self.radial_deadzone)
                    return False
                GLib.idle_add(update_direction)

            if self.on_radial_menu_changed:
                self.on_radial_menu_changed(self.radial_menu_visible, self.selected_direction)

    def _confirm_radial_selection(self):
        """Confirm the current radial menu selection."""
        if self.selected_direction:
            action = self.radial_store.action(self.selected_direction)
            if self.debug:
                print(f"Radial: {self.selected_direction.label} -> {action.label}")
            self._perform_action(action, f"Radial {self.selected_direction.label}")

        self.radial_menu_visible = False
        self.selected_direction = None

        # Hide GTK radial menu
        if self.radial_controller and HAS_GTK:
            GLib.idle_add(self.radial_controller.hide)

        if self.on_radial_menu_changed:
            self.on_radial_menu_changed(False, None)

    def _cancel_radial_menu(self):
        """Cancel the radial menu."""
        self.radial_menu_visible = False
        self.selected_direction = None

        # Hide GTK radial menu
        if self.radial_controller and HAS_GTK:
            GLib.idle_add(self.radial_controller.hide)

        if self.on_radial_menu_changed:
            self.on_radial_menu_changed(False, None)

    def set_enabled(self, enabled: bool):
        """Enable or disable the mapper."""
        self.is_enabled = enabled
        if self.debug:
            print(f"Enabled: {enabled}")
        if self.on_enabled_changed:
            self.on_enabled_changed(enabled)

    def start(self) -> bool:
        """Start the controller mapper."""
        success = self.gamepad.start()
        if success:
            # Print mapping summary
            summary = self.mapping_store.mapping_summary()
            mapping_str = ", ".join(f"{m['label']}->{m['detail']}" for m in summary)
            print(f"Mapped: {mapping_str}")
        return success

    def stop(self):
        """Stop the controller mapper."""
        self.gamepad.stop()
