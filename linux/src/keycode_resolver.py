"""
MashDeck Linux - Key Code Resolver
Maps key names to Linux evdev key codes
"""

from typing import Optional, List, Set
from models import KeyModifier

# evdev key codes (from linux/input-event-codes.h)
# These are the standard Linux kernel key codes

KEY_CODES = {
    # Letters
    "A": 30, "B": 48, "C": 46, "D": 32, "E": 18, "F": 33, "G": 34, "H": 35,
    "I": 23, "J": 36, "K": 37, "L": 38, "M": 50, "N": 49, "O": 24, "P": 25,
    "Q": 16, "R": 19, "S": 31, "T": 20, "U": 22, "V": 47, "W": 17, "X": 45,
    "Y": 21, "Z": 44,

    # Numbers
    "0": 11, "1": 2, "2": 3, "3": 4, "4": 5, "5": 6, "6": 7, "7": 8, "8": 9, "9": 10,

    # Function keys
    "F1": 59, "F2": 60, "F3": 61, "F4": 62, "F5": 63, "F6": 64,
    "F7": 65, "F8": 66, "F9": 67, "F10": 68, "F11": 87, "F12": 88,
    "F13": 183, "F14": 184, "F15": 185, "F16": 186, "F17": 187,
    "F18": 188, "F19": 189, "F20": 190,

    # Navigation
    "Tab": 15,
    "Return": 28,
    "Escape": 1,
    "Space": 57,
    "Delete": 14,  # Backspace
    "Forward Delete": 111,  # Delete key
    "Home": 102,
    "End": 107,
    "Page Up": 104,
    "Page Down": 109,
    "Arrow Up": 103,
    "Arrow Down": 108,
    "Arrow Left": 105,
    "Arrow Right": 106,

    # Modifiers (not typically used as main keys, but included for completeness)
    "Ctrl": 29,
    "Alt": 56,
    "Shift": 42,
    "Super": 125,
}

MODIFIER_KEY_CODES = {
    KeyModifier.CTRL: 29,    # KEY_LEFTCTRL
    KeyModifier.ALT: 56,     # KEY_LEFTALT
    KeyModifier.SHIFT: 42,   # KEY_LEFTSHIFT
    KeyModifier.SUPER: 125,  # KEY_LEFTMETA
}


def key_code(key: str) -> Optional[int]:
    """Get the Linux evdev key code for a key name."""
    from models import KeyCombo
    normalized = KeyCombo.normalize_key(key)
    return KEY_CODES.get(normalized)


def modifier_key_codes(modifiers: Set[KeyModifier]) -> List[int]:
    """Get the list of modifier key codes in display order."""
    codes = []
    for modifier in KeyModifier.display_order():
        if modifier in modifiers:
            code = MODIFIER_KEY_CODES.get(modifier)
            if code:
                codes.append(code)
    return codes


def key_name_from_code(code: int) -> Optional[str]:
    """Get the key name from a Linux evdev key code."""
    for name, c in KEY_CODES.items():
        if c == code:
            return name
    return None
