"""
MashDeck Linux - Core Models
Shared data structures matching the macOS app
"""

from enum import Enum, auto
from dataclasses import dataclass, field
from typing import Optional, Set, List, Dict, Any
import base64
import json


class KeyModifier(Enum):
    CTRL = "ctrl"
    ALT = "alt"      # Option on macOS
    SUPER = "super"  # Command on macOS, Super/Win on Linux
    SHIFT = "shift"

    @property
    def display_name(self) -> str:
        names = {
            KeyModifier.CTRL: "Ctrl",
            KeyModifier.ALT: "Alt",
            KeyModifier.SUPER: "Super",
            KeyModifier.SHIFT: "Shift",
        }
        return names[self]

    @property
    def symbol(self) -> str:
        symbols = {
            KeyModifier.CTRL: "^",
            KeyModifier.ALT: "⎇",
            KeyModifier.SUPER: "◆",
            KeyModifier.SHIFT: "⇧",
        }
        return symbols[self]

    @property
    def compact_token(self) -> str:
        tokens = {
            KeyModifier.CTRL: "C",
            KeyModifier.ALT: "O",  # Keep compatible with macOS 'option'
            KeyModifier.SUPER: "M",  # Keep compatible with macOS 'command'
            KeyModifier.SHIFT: "S",
        }
        return tokens[self]

    @classmethod
    def from_compact_token(cls, token: str) -> Optional["KeyModifier"]:
        mapping = {
            "C": cls.CTRL,
            "O": cls.ALT,
            "M": cls.SUPER,
            "S": cls.SHIFT,
        }
        return mapping.get(token.upper())

    @classmethod
    def display_order(cls) -> List["KeyModifier"]:
        return [cls.CTRL, cls.ALT, cls.SUPER, cls.SHIFT]


@dataclass
class KeyCombo:
    key: str
    modifiers: Set[KeyModifier] = field(default_factory=set)

    @property
    def human_readable(self) -> str:
        ordered = [m for m in KeyModifier.display_order() if m in self.modifiers]
        tokens = [m.display_name for m in ordered]
        key_token = self.normalize_key(self.key)
        if not tokens:
            return key_token
        return "-".join(tokens + [key_token])

    @property
    def symbols(self) -> str:
        ordered = [m for m in KeyModifier.display_order() if m in self.modifiers]
        mod_symbols = "".join(m.symbol for m in ordered)
        key_token = self.normalize_key(self.key)
        return f"{mod_symbols}{key_token}" if mod_symbols else key_token

    @property
    def compact_token(self) -> str:
        ordered = [m for m in KeyModifier.display_order() if m in self.modifiers]
        tokens = [m.compact_token for m in ordered]
        key_token = self.normalize_key(self.key)
        if not tokens:
            return key_token
        return f"{'-'.join(tokens)}:{key_token}"

    @classmethod
    def from_compact_token(cls, compact: str) -> Optional["KeyCombo"]:
        trimmed = compact.strip()
        if not trimmed:
            return None

        parts = trimmed.split(":", 1)
        if len(parts) == 2:
            modifier_part, key_part = parts
        else:
            modifier_part, key_part = "", parts[0]

        normalized_key = cls.normalize_key(key_part)
        if not cls.is_valid_key_token(normalized_key):
            return None

        modifiers: Set[KeyModifier] = set()
        if modifier_part:
            for token in modifier_part.split("-"):
                if token:
                    mod = KeyModifier.from_compact_token(token)
                    if mod is None:
                        return None
                    modifiers.add(mod)

        return cls(key=normalized_key, modifiers=modifiers)

    @staticmethod
    def normalize_key(raw: str) -> str:
        trimmed = raw.strip()
        if len(trimmed) == 1:
            return trimmed.upper()

        lower = trimmed.lower()
        named_keys = {
            "tab": "Tab",
            "return": "Return",
            "enter": "Return",
            "escape": "Escape",
            "esc": "Escape",
            "space": "Space",
            "delete": "Delete",
            "backspace": "Delete",
            "forward delete": "Forward Delete",
            "forwarddelete": "Forward Delete",
            "home": "Home",
            "end": "End",
            "page up": "Page Up",
            "pageup": "Page Up",
            "page down": "Page Down",
            "pagedown": "Page Down",
            "arrow up": "Arrow Up",
            "arrow down": "Arrow Down",
            "arrow left": "Arrow Left",
            "arrow right": "Arrow Right",
            "up": "Arrow Up",
            "down": "Arrow Down",
            "left": "Arrow Left",
            "right": "Arrow Right",
        }

        if lower in named_keys:
            return named_keys[lower]

        if lower.startswith("f") and lower[1:].isdigit():
            num = int(lower[1:])
            if 1 <= num <= 20:
                return f"F{num}"

        return trimmed

    @staticmethod
    def is_valid_key_token(raw: str) -> bool:
        normalized = KeyCombo.normalize_key(raw)
        if len(normalized) == 1:
            return normalized.isalnum()

        named_keys = {
            "Tab", "Return", "Escape", "Space", "Delete", "Forward Delete",
            "Home", "End", "Page Up", "Page Down",
            "Arrow Up", "Arrow Down", "Arrow Left", "Arrow Right",
        }
        if normalized in named_keys:
            return True

        if normalized.startswith("F") and normalized[1:].isdigit():
            num = int(normalized[1:])
            return 1 <= num <= 20

        return False


class ControlInput(Enum):
    A = "a"
    B = "b"
    L2 = "l2"
    R2 = "r2"
    L1 = "l1"
    R1 = "r1"
    L3 = "l3"
    R3 = "r3"
    X = "x"
    Y = "y"
    START = "start"
    SELECT = "select"
    DPAD_UP = "dpadUp"
    DPAD_DOWN = "dpadDown"
    RIGHT_STICK_Y = "rightStickY"

    @property
    def label(self) -> str:
        labels = {
            ControlInput.A: "A",
            ControlInput.B: "B",
            ControlInput.L2: "L2",
            ControlInput.R2: "R2",
            ControlInput.L1: "L1",
            ControlInput.R1: "R1",
            ControlInput.L3: "L3",
            ControlInput.R3: "R3",
            ControlInput.X: "X",
            ControlInput.Y: "Y",
            ControlInput.START: "Start",
            ControlInput.SELECT: "Select",
            ControlInput.DPAD_UP: "Dpad Up",
            ControlInput.DPAD_DOWN: "Dpad Down",
            ControlInput.RIGHT_STICK_Y: "Right Stick Y",
        }
        return labels[self]


class ActionType(Enum):
    COMBO = "combo"
    WORKSPACE_LEFT = "spaceLeft"
    WORKSPACE_RIGHT = "spaceRight"
    WINDOW_CYCLE = "windowCycle"
    TOGGLE_ENABLED = "toggleEnabled"
    RADIAL_MENU = "radialMenu"
    COMMAND = "command"
    SCROLL_Y = "scrollY"
    NONE = "none"


@dataclass
class MappingAction:
    action_type: ActionType
    combo: Optional[KeyCombo] = None
    command: Optional[str] = None

    @property
    def label(self) -> str:
        if self.action_type == ActionType.COMBO and self.combo:
            return self.combo.human_readable
        elif self.action_type == ActionType.WORKSPACE_LEFT:
            return "Workspace left (system)"
        elif self.action_type == ActionType.WORKSPACE_RIGHT:
            return "Workspace right (system)"
        elif self.action_type == ActionType.WINDOW_CYCLE:
            return "Window cycle (system)"
        elif self.action_type == ActionType.TOGGLE_ENABLED:
            return "Toggle Enable/Disable"
        elif self.action_type == ActionType.RADIAL_MENU:
            return "Radial Menu"
        elif self.action_type == ActionType.COMMAND and self.command:
            trimmed = self.command.strip()
            if not trimmed:
                return "Command"
            clipped = trimmed[:36] + "..." if len(trimmed) > 36 else trimmed
            return f"Command: {clipped}"
        elif self.action_type == ActionType.SCROLL_Y:
            return "Scroll (variable speed)"
        return "None"

    @property
    def storage_value(self) -> str:
        if self.action_type == ActionType.COMBO and self.combo:
            return f"combo:{self.combo.compact_token}"
        elif self.action_type == ActionType.COMMAND and self.command:
            encoded = base64.b64encode(self.command.encode()).decode()
            return f"command:{encoded}"
        return self.action_type.value

    @classmethod
    def from_storage(cls, value: Optional[str]) -> Optional["MappingAction"]:
        if not value:
            return None

        if value == "scrollY":
            return cls(action_type=ActionType.SCROLL_Y)
        if value == "none":
            return cls(action_type=ActionType.NONE)

        if value.startswith("combo:"):
            token = value[6:]
            combo = KeyCombo.from_compact_token(token)
            if combo:
                return cls(action_type=ActionType.COMBO, combo=combo)

        simple_actions = {
            "spaceLeft": ActionType.WORKSPACE_LEFT,
            "spaceRight": ActionType.WORKSPACE_RIGHT,
            "windowCycle": ActionType.WINDOW_CYCLE,
            "toggleEnabled": ActionType.TOGGLE_ENABLED,
            "radialMenu": ActionType.RADIAL_MENU,
        }
        if value in simple_actions:
            return cls(action_type=simple_actions[value])

        if value.startswith("command:"):
            token = value[8:]
            try:
                command = base64.b64decode(token).decode()
                return cls(action_type=ActionType.COMMAND, command=command)
            except Exception:
                return None

        # Legacy compatibility
        legacy = {
            "ctrlTab": cls(ActionType.COMBO, KeyCombo("Tab", {KeyModifier.CTRL})),
            "ctrlShiftTab": cls(ActionType.COMBO, KeyCombo("Tab", {KeyModifier.CTRL, KeyModifier.SHIFT})),
            "cmdTab": cls(ActionType.COMBO, KeyCombo("Tab", {KeyModifier.SUPER})),
            "optionF1": cls(ActionType.COMBO, KeyCombo("F1", {KeyModifier.ALT})),
            "returnKey": cls(ActionType.COMBO, KeyCombo("Return", set())),
            "arrowUp": cls(ActionType.COMBO, KeyCombo("Arrow Up", set())),
            "arrowDown": cls(ActionType.COMBO, KeyCombo("Arrow Down", set())),
        }
        return legacy.get(value)

    @classmethod
    def none(cls) -> "MappingAction":
        return cls(action_type=ActionType.NONE)

    @classmethod
    def combo_action(cls, key: str, modifiers: List[KeyModifier]) -> "MappingAction":
        return cls(action_type=ActionType.COMBO, combo=KeyCombo(key, set(modifiers)))


class RadialDirection(Enum):
    EAST = 0
    NORTH_EAST = 1
    NORTH = 2
    NORTH_WEST = 3
    WEST = 4
    SOUTH_WEST = 5
    SOUTH = 6
    SOUTH_EAST = 7

    @property
    def label(self) -> str:
        labels = {
            RadialDirection.NORTH: "North",
            RadialDirection.NORTH_EAST: "North East",
            RadialDirection.EAST: "East",
            RadialDirection.SOUTH_EAST: "South East",
            RadialDirection.SOUTH: "South",
            RadialDirection.SOUTH_WEST: "South West",
            RadialDirection.WEST: "West",
            RadialDirection.NORTH_WEST: "North West",
        }
        return labels[self]

    @property
    def angle_radians(self) -> float:
        import math
        angles = {
            RadialDirection.EAST: 0,
            RadialDirection.NORTH_EAST: math.pi / 4,
            RadialDirection.NORTH: math.pi / 2,
            RadialDirection.NORTH_WEST: 3 * math.pi / 4,
            RadialDirection.WEST: math.pi,
            RadialDirection.SOUTH_WEST: 5 * math.pi / 4,
            RadialDirection.SOUTH: 3 * math.pi / 2,
            RadialDirection.SOUTH_EAST: 7 * math.pi / 4,
        }
        return angles[self]

    @classmethod
    def from_coordinates(cls, x: float, y: float) -> Optional["RadialDirection"]:
        import math
        magnitude = math.hypot(x, y)
        if magnitude <= 0:
            return None
        angle = math.atan2(y, x)
        normalized = angle if angle >= 0 else (angle + 2 * math.pi)
        sector = int((normalized + (math.pi / 8)) / (math.pi / 4)) % 8
        return cls(sector)


@dataclass
class RadialMenuSlot:
    direction: RadialDirection
    action: MappingAction
    label: str = ""
    icon: str = ""
    color: Optional[str] = None
    image_path: Optional[str] = None

    @property
    def display_label(self) -> str:
        trimmed = self.label.strip()
        if trimmed:
            return trimmed
        if self.action.action_type == ActionType.NONE:
            return self.direction.label
        return self.action.label
