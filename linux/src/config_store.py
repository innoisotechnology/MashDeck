"""
MashDeck Linux - Configuration Store
Handles loading and saving mappings and radial menu configuration
"""

import json
import os
from pathlib import Path
from typing import Optional, Dict, Callable, List
from models import (
    ControlInput, MappingAction, ActionType, KeyCombo, KeyModifier,
    RadialDirection, RadialMenuSlot
)


class MappingStore:
    """Stores button-to-action mappings."""

    def __init__(self, config_dir: Optional[Path] = None):
        if config_dir is None:
            config_dir = Path.home() / ".config" / "mashdeck"
        self.config_dir = config_dir
        self.config_file = config_dir / "mappings.json"
        self._cache: Dict[str, str] = {}
        self.on_change: Optional[Callable[[], None]] = None
        self._load()

    def _load(self):
        """Load mappings from disk."""
        if self.config_file.exists():
            try:
                with open(self.config_file) as f:
                    self._cache = json.load(f)
            except (json.JSONDecodeError, IOError):
                self._cache = {}
        else:
            self._cache = {}

    def _save(self):
        """Save mappings to disk."""
        self.config_dir.mkdir(parents=True, exist_ok=True)
        with open(self.config_file, "w") as f:
            json.dump(self._cache, f, indent=2, sort_keys=True)

    def action(self, input_: ControlInput) -> MappingAction:
        """Get the action for a control input."""
        stored = self._cache.get(input_.value)
        action = MappingAction.from_storage(stored)
        if action:
            return action
        return self._default_mapping().get(input_, MappingAction.none())

    def set_action(self, action: MappingAction, input_: ControlInput):
        """Set the action for a control input."""
        self._cache[input_.value] = action.storage_value
        self._save()
        if self.on_change:
            self.on_change()

    def set_actions(self, actions: Dict[ControlInput, MappingAction]):
        """Set multiple actions at once."""
        for input_, action in actions.items():
            self._cache[input_.value] = action.storage_value
        self._save()
        if self.on_change:
            self.on_change()

    def reset_to_defaults(self):
        """Reset all mappings to defaults."""
        self._cache = {}
        self._save()
        if self.on_change:
            self.on_change()

    def mapping_summary(self) -> List[Dict[str, str]]:
        """Get a summary of all mappings."""
        return [
            {"label": input_.label, "detail": self.action(input_).label}
            for input_ in ControlInput
        ]

    def export_mappings(self, path: Path):
        """Export mappings to a file."""
        payload = {
            input_.value: self.action(input_).storage_value
            for input_ in ControlInput
        }
        with open(path, "w") as f:
            json.dump(payload, f, indent=2, sort_keys=True)

    def load_mappings(self, path: Path) -> Dict[ControlInput, MappingAction]:
        """Load mappings from a file."""
        with open(path) as f:
            data = json.load(f)

        result = {}
        for key, value in data.items():
            try:
                input_ = ControlInput(key)
                action = MappingAction.from_storage(value)
                if action:
                    result[input_] = action
            except ValueError:
                continue
        return result

    def default_action(self, input_: ControlInput) -> MappingAction:
        """Get the default action for a control input."""
        return self._default_mapping().get(input_, MappingAction.none())

    @staticmethod
    def _default_mapping() -> Dict[ControlInput, MappingAction]:
        """Default button mappings."""
        return {
            ControlInput.A: MappingAction.none(),
            ControlInput.B: MappingAction.none(),
            ControlInput.L2: MappingAction(ActionType.WORKSPACE_LEFT),
            ControlInput.R2: MappingAction(ActionType.WORKSPACE_RIGHT),
            ControlInput.L1: MappingAction.combo_action("Tab", [KeyModifier.CTRL, KeyModifier.SHIFT]),
            ControlInput.R1: MappingAction.combo_action("Tab", [KeyModifier.CTRL]),
            ControlInput.L3: MappingAction.none(),
            ControlInput.R3: MappingAction.none(),
            ControlInput.X: MappingAction.combo_action("Tab", [KeyModifier.SUPER]),
            ControlInput.Y: MappingAction.combo_action("F1", [KeyModifier.ALT]),
            ControlInput.START: MappingAction.combo_action("Return", []),
            ControlInput.SELECT: MappingAction(ActionType.WINDOW_CYCLE),
            ControlInput.DPAD_UP: MappingAction.combo_action("Arrow Up", []),
            ControlInput.DPAD_DOWN: MappingAction.combo_action("Arrow Down", []),
            ControlInput.RIGHT_STICK_Y: MappingAction(ActionType.SCROLL_Y),
        }


class RadialMenuStore:
    """Stores radial menu configuration."""

    def __init__(self, config_dir: Optional[Path] = None):
        if config_dir is None:
            config_dir = Path.home() / ".config" / "mashdeck"
        self.config_dir = config_dir
        self.config_file = config_dir / "radial.json"
        self._cache: Dict[str, Dict] = {}
        self._load()

    def _load(self):
        """Load radial config from disk."""
        if self.config_file.exists():
            try:
                with open(self.config_file) as f:
                    self._cache = json.load(f)
            except (json.JSONDecodeError, IOError):
                self._cache = {}
        else:
            self._cache = {}

    def _save(self):
        """Save radial config to disk."""
        self.config_dir.mkdir(parents=True, exist_ok=True)
        with open(self.config_file, "w") as f:
            json.dump(self._cache, f, indent=2)

    def _get_slot_data(self, direction: RadialDirection) -> Dict:
        key = str(direction.value)
        return self._cache.get(key, {})

    def _set_slot_data(self, direction: RadialDirection, data: Dict):
        key = str(direction.value)
        self._cache[key] = data
        self._save()

    def action(self, direction: RadialDirection) -> MappingAction:
        """Get the action for a radial direction."""
        data = self._get_slot_data(direction)
        action = MappingAction.from_storage(data.get("action"))
        return action if action else MappingAction.none()

    def set_action(self, action: MappingAction, direction: RadialDirection):
        """Set the action for a radial direction."""
        data = self._get_slot_data(direction)
        data["action"] = action.storage_value
        self._set_slot_data(direction, data)

    def label(self, direction: RadialDirection) -> str:
        """Get the label for a radial direction."""
        return self._get_slot_data(direction).get("label", "")

    def set_label(self, label: str, direction: RadialDirection):
        """Set the label for a radial direction."""
        data = self._get_slot_data(direction)
        data["label"] = label
        self._set_slot_data(direction, data)

    def icon(self, direction: RadialDirection) -> str:
        """Get the icon for a radial direction."""
        return self._get_slot_data(direction).get("icon", "")

    def set_icon(self, icon: str, direction: RadialDirection):
        """Set the icon for a radial direction."""
        data = self._get_slot_data(direction)
        data["icon"] = icon
        self._set_slot_data(direction, data)

    def color(self, direction: RadialDirection) -> Optional[str]:
        """Get the color (hex) for a radial direction."""
        return self._get_slot_data(direction).get("color")

    def set_color(self, color: str, direction: RadialDirection):
        """Set the color (hex) for a radial direction."""
        data = self._get_slot_data(direction)
        data["color"] = color
        self._set_slot_data(direction, data)

    def image_path(self, direction: RadialDirection) -> Optional[str]:
        """Get the image path for a radial direction."""
        return self._get_slot_data(direction).get("image_path")

    def set_image_path(self, path: str, direction: RadialDirection):
        """Set the image path for a radial direction."""
        data = self._get_slot_data(direction)
        data["image_path"] = path
        self._set_slot_data(direction, data)

    def slots(self) -> List[RadialMenuSlot]:
        """Get all radial menu slots."""
        return [
            RadialMenuSlot(
                direction=direction,
                action=self.action(direction),
                label=self.label(direction),
                icon=self.icon(direction),
                color=self.color(direction),
                image_path=self.image_path(direction),
            )
            for direction in RadialDirection
        ]

    def reset_to_defaults(self):
        """Reset radial menu to defaults."""
        self._cache = {}
        self._save()


# Default radial slot colors matching macOS app
RADIAL_SLOT_COLORS = [
    "#2196F3",  # Blue
    "#00BCD4",  # Cyan
    "#009688",  # Teal
    "#4DB6AC",  # Mint
    "#4CAF50",  # Green
    "#FFEB3B",  # Yellow
    "#FF9800",  # Orange
    "#E91E63",  # Pink
]
