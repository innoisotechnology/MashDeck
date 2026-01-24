"""
MashDeck Linux - Window Manager Integration
Handles workspace switching and window cycling using wmctrl/xdotool or DBUS
"""

import subprocess
import os
from typing import Optional


class WindowManager:
    """Interface for window manager operations."""

    def switch_workspace(self, direction: str) -> bool:
        """Switch to adjacent workspace. Direction: 'prev' or 'next'."""
        raise NotImplementedError

    def cycle_windows(self) -> bool:
        """Cycle through windows in current workspace."""
        raise NotImplementedError


class WmctrlWindowManager(WindowManager):
    """Window manager using wmctrl (X11)."""

    def __init__(self):
        self.available = self._check_wmctrl()

    def _check_wmctrl(self) -> bool:
        try:
            result = subprocess.run(
                ["which", "wmctrl"],
                capture_output=True,
                timeout=2
            )
            return result.returncode == 0
        except (subprocess.SubprocessError, FileNotFoundError):
            return False

    def _get_current_workspace(self) -> Optional[int]:
        """Get the current workspace number."""
        try:
            result = subprocess.run(
                ["wmctrl", "-d"],
                capture_output=True,
                text=True,
                timeout=2
            )
            if result.returncode != 0:
                return None

            for line in result.stdout.strip().split("\n"):
                parts = line.split()
                if len(parts) >= 2 and parts[1] == "*":
                    return int(parts[0])
            return None
        except (subprocess.SubprocessError, ValueError):
            return None

    def _get_workspace_count(self) -> int:
        """Get the total number of workspaces."""
        try:
            result = subprocess.run(
                ["wmctrl", "-d"],
                capture_output=True,
                text=True,
                timeout=2
            )
            if result.returncode != 0:
                return 0
            return len(result.stdout.strip().split("\n"))
        except subprocess.SubprocessError:
            return 0

    def switch_workspace(self, direction: str) -> bool:
        if not self.available:
            return False

        current = self._get_current_workspace()
        total = self._get_workspace_count()

        if current is None or total == 0:
            return False

        if direction == "prev":
            target = (current - 1) % total
        else:
            target = (current + 1) % total

        try:
            result = subprocess.run(
                ["wmctrl", "-s", str(target)],
                capture_output=True,
                timeout=2
            )
            return result.returncode == 0
        except subprocess.SubprocessError:
            return False

    def cycle_windows(self) -> bool:
        """Cycle windows using wmctrl."""
        if not self.available:
            return False

        try:
            # Get list of windows on current desktop
            result = subprocess.run(
                ["wmctrl", "-l"],
                capture_output=True,
                text=True,
                timeout=2
            )
            if result.returncode != 0:
                return False

            # Parse window list and cycle
            windows = []
            current_desktop = self._get_current_workspace()
            for line in result.stdout.strip().split("\n"):
                parts = line.split(None, 4)
                if len(parts) >= 3:
                    window_id = parts[0]
                    desktop = int(parts[1])
                    if desktop == current_desktop or desktop == -1:
                        windows.append(window_id)

            if len(windows) < 2:
                return False

            # Activate next window (simple rotation)
            # This is a basic implementation; a more sophisticated one would
            # track the current focused window
            subprocess.run(
                ["wmctrl", "-i", "-a", windows[0]],
                capture_output=True,
                timeout=2
            )
            return True
        except (subprocess.SubprocessError, ValueError, IndexError):
            return False


class GnomeWindowManager(WindowManager):
    """Window manager using GNOME Shell D-Bus interface."""

    def __init__(self):
        self.available = self._check_gnome()

    def _check_gnome(self) -> bool:
        """Check if GNOME Shell is available."""
        try:
            result = subprocess.run(
                ["gdbus", "call", "--session",
                 "--dest", "org.gnome.Shell",
                 "--object-path", "/org/gnome/Shell",
                 "--method", "org.freedesktop.DBus.Properties.Get",
                 "org.gnome.Shell", "ShellVersion"],
                capture_output=True,
                timeout=2
            )
            return result.returncode == 0
        except (subprocess.SubprocessError, FileNotFoundError):
            return False

    def switch_workspace(self, direction: str) -> bool:
        if not self.available:
            return False

        # Use GNOME keyboard shortcut simulation
        action = "switch-to-workspace-left" if direction == "prev" else "switch-to-workspace-right"
        try:
            # This uses dbus to trigger the workspace switch
            subprocess.run(
                ["gdbus", "call", "--session",
                 "--dest", "org.gnome.Shell",
                 "--object-path", "/org/gnome/Shell",
                 "--method", "org.gnome.Shell.Eval",
                 f"global.display.get_workspace_manager().get_active_workspace().get_neighbor(Meta.MotionDirection.{'LEFT' if direction == 'prev' else 'RIGHT'}).activate(global.get_current_time())"],
                capture_output=True,
                timeout=2
            )
            return True
        except subprocess.SubprocessError:
            return False

    def cycle_windows(self) -> bool:
        if not self.available:
            return False

        try:
            # Trigger Alt+Tab equivalent via GNOME Shell
            subprocess.run(
                ["gdbus", "call", "--session",
                 "--dest", "org.gnome.Shell",
                 "--object-path", "/org/gnome/Shell",
                 "--method", "org.gnome.Shell.Eval",
                 "imports.ui.altTab.getWindowsForBinding().length > 0 && imports.ui.main.activateWindow(imports.ui.altTab.getWindowsForBinding()[1])"],
                capture_output=True,
                timeout=2
            )
            return True
        except subprocess.SubprocessError:
            return False


class KDEWindowManager(WindowManager):
    """Window manager using KDE/KWin D-Bus interface."""

    def __init__(self):
        self.available = self._check_kwin()

    def _check_kwin(self) -> bool:
        """Check if KWin is available."""
        try:
            result = subprocess.run(
                ["qdbus", "org.kde.KWin", "/KWin", "org.kde.KWin.supportInformation"],
                capture_output=True,
                timeout=2
            )
            return result.returncode == 0
        except (subprocess.SubprocessError, FileNotFoundError):
            return False

    def switch_workspace(self, direction: str) -> bool:
        if not self.available:
            return False

        try:
            method = "previousDesktop" if direction == "prev" else "nextDesktop"
            subprocess.run(
                ["qdbus", "org.kde.kglobalaccel", "/component/kwin",
                 "invokeShortcut", f"Switch to {'Previous' if direction == 'prev' else 'Next'} Desktop"],
                capture_output=True,
                timeout=2
            )
            return True
        except subprocess.SubprocessError:
            return False

    def cycle_windows(self) -> bool:
        if not self.available:
            return False

        try:
            subprocess.run(
                ["qdbus", "org.kde.kglobalaccel", "/component/kwin",
                 "invokeShortcut", "Walk Through Windows"],
                capture_output=True,
                timeout=2
            )
            return True
        except subprocess.SubprocessError:
            return False


class KeyComboFallbackManager(WindowManager):
    """Fallback that uses keyboard shortcuts."""

    def __init__(self, keyboard_injector):
        self.injector = keyboard_injector

    def switch_workspace(self, direction: str) -> bool:
        from models import KeyCombo, KeyModifier
        # Ctrl+Left/Right for workspace switching
        key = "Arrow Left" if direction == "prev" else "Arrow Right"
        combo = KeyCombo(key, {KeyModifier.CTRL})
        self.injector.send_combo(combo)
        return True

    def cycle_windows(self) -> bool:
        from models import KeyCombo, KeyModifier
        # Alt+Tab for window cycling
        combo = KeyCombo("Tab", {KeyModifier.ALT})
        self.injector.send_combo(combo)
        return True


def create_window_manager(keyboard_injector=None) -> WindowManager:
    """Create the best available window manager."""
    # Check for specific desktop environments
    desktop = os.environ.get("XDG_CURRENT_DESKTOP", "").lower()
    session = os.environ.get("DESKTOP_SESSION", "").lower()

    if "gnome" in desktop or "gnome" in session:
        wm = GnomeWindowManager()
        if wm.available:
            print("Using GNOME window manager integration")
            return wm

    if "kde" in desktop or "plasma" in session:
        wm = KDEWindowManager()
        if wm.available:
            print("Using KDE window manager integration")
            return wm

    # Try wmctrl for X11
    if not os.environ.get("WAYLAND_DISPLAY"):
        wm = WmctrlWindowManager()
        if wm.available:
            print("Using wmctrl for window management")
            return wm

    # Fallback to keyboard shortcuts
    if keyboard_injector:
        print("Using keyboard shortcut fallback for window management")
        return KeyComboFallbackManager(keyboard_injector)

    print("No window manager integration available")
    return WmctrlWindowManager()  # Return non-functional manager
