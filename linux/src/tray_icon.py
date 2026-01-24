"""
MashDeck Linux - System Tray Icon
Provides system tray integration using pystray
"""

import os
import threading
from typing import Optional, Callable
from pathlib import Path


class TrayIcon:
    """System tray icon for MashDeck."""

    def __init__(self):
        self._icon = None
        self._running = False
        self._enabled = True
        self._connected = False

        # Callbacks
        self.on_quit: Optional[Callable[[], None]] = None
        self.on_toggle_enabled: Optional[Callable[[], None]] = None
        self.on_open_config: Optional[Callable[[], None]] = None

        # Find icon path (use shared assets)
        self._icon_path = self._find_icon()

    def _find_icon(self) -> Optional[Path]:
        """Find the MashDeck icon."""
        # Look for shared assets
        possible_paths = [
            Path(__file__).parent.parent.parent / "assets" / "icon" / "mashdeck-1024.png",
            Path.home() / ".local" / "share" / "mashdeck" / "icon.png",
            Path("/usr/share/mashdeck/icon.png"),
        ]

        for path in possible_paths:
            if path.exists():
                return path

        return None

    def _create_image(self):
        """Create the tray icon image."""
        try:
            from PIL import Image

            if self._icon_path and self._icon_path.exists():
                # Load and resize the icon
                img = Image.open(self._icon_path)
                img = img.resize((64, 64), Image.Resampling.LANCZOS)
                return img
            else:
                # Create a simple fallback icon
                img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
                from PIL import ImageDraw
                draw = ImageDraw.Draw(img)

                # Draw a simple gamepad icon
                if self._enabled:
                    color = (76, 175, 80, 255)  # Green when enabled
                else:
                    color = (158, 158, 158, 255)  # Gray when disabled

                # Body
                draw.rounded_rectangle(
                    [8, 16, 56, 48],
                    radius=8,
                    fill=color
                )
                # Thumbsticks
                draw.ellipse([14, 22, 26, 34], fill=(255, 255, 255, 255))
                draw.ellipse([38, 30, 50, 42], fill=(255, 255, 255, 255))
                # Buttons
                draw.ellipse([34, 20, 40, 26], fill=(255, 255, 255, 255))
                draw.ellipse([44, 24, 50, 30], fill=(255, 255, 255, 255))

                return img

        except ImportError:
            return None

    def _create_menu(self):
        """Create the tray menu."""
        try:
            import pystray
        except ImportError:
            return None

        def make_toggle():
            return pystray.MenuItem(
                "Enabled" if self._enabled else "Disabled",
                lambda: self._on_toggle(),
                checked=lambda item: self._enabled
            )

        def make_status():
            status = "Connected" if self._connected else "No controller"
            return pystray.MenuItem(status, None, enabled=False)

        items = [
            make_status(),
            pystray.Menu.SEPARATOR,
            make_toggle(),
            pystray.MenuItem("Settings...", self._on_settings),
            pystray.Menu.SEPARATOR,
            pystray.MenuItem("Quit MashDeck", self._on_quit),
        ]

        return pystray.Menu(*items)

    def _on_toggle(self):
        """Handle enable/disable toggle."""
        if self.on_toggle_enabled:
            self.on_toggle_enabled()

    def _on_settings(self):
        """Handle settings menu item."""
        if self.on_open_config:
            self.on_open_config()

    def _on_quit(self):
        """Handle quit menu item."""
        if self.on_quit:
            self.on_quit()
        self.stop()

    def update_enabled(self, enabled: bool):
        """Update the enabled state."""
        self._enabled = enabled
        self._update_icon()

    def update_connected(self, connected: bool):
        """Update the connection state."""
        self._connected = connected
        self._update_icon()

    def _update_icon(self):
        """Update the tray icon."""
        if self._icon:
            try:
                self._icon.icon = self._create_image()
                self._icon.menu = self._create_menu()
            except Exception:
                pass

    def start(self):
        """Start the tray icon in a background thread."""
        try:
            import pystray
        except ImportError:
            print("pystray not installed. Run: pip install pystray")
            return False

        image = self._create_image()
        if image is None:
            print("Could not create tray icon image")
            return False

        self._icon = pystray.Icon(
            name="mashdeck",
            icon=image,
            title="MashDeck",
            menu=self._create_menu()
        )

        self._running = True

        # Run in background thread
        thread = threading.Thread(target=self._icon.run, daemon=True)
        thread.start()

        return True

    def stop(self):
        """Stop the tray icon."""
        self._running = False
        if self._icon:
            try:
                self._icon.stop()
            except Exception:
                pass


class AppIndicatorTrayIcon(TrayIcon):
    """Alternative tray icon using AppIndicator3 (for GNOME/Unity)."""

    def start(self):
        """Start using AppIndicator3."""
        try:
            import gi
            gi.require_version("AppIndicator3", "0.1")
            gi.require_version("Gtk", "3.0")
            from gi.repository import AppIndicator3, Gtk

            # Create indicator
            indicator = AppIndicator3.Indicator.new(
                "mashdeck",
                "input-gaming",  # Use a system icon as fallback
                AppIndicator3.IndicatorCategory.APPLICATION_STATUS
            )
            indicator.set_status(AppIndicator3.IndicatorStatus.ACTIVE)

            # Try to use custom icon
            if self._icon_path and self._icon_path.exists():
                indicator.set_icon_full(str(self._icon_path), "MashDeck")

            # Create menu
            menu = Gtk.Menu()

            # Status item
            status_item = Gtk.MenuItem(label="No controller" if not self._connected else "Connected")
            status_item.set_sensitive(False)
            menu.append(status_item)

            menu.append(Gtk.SeparatorMenuItem())

            # Enable toggle
            enable_item = Gtk.CheckMenuItem(label="Enabled")
            enable_item.set_active(self._enabled)
            enable_item.connect("toggled", lambda w: self._on_toggle())
            menu.append(enable_item)

            # Settings
            settings_item = Gtk.MenuItem(label="Settings...")
            settings_item.connect("activate", lambda w: self._on_settings())
            menu.append(settings_item)

            menu.append(Gtk.SeparatorMenuItem())

            # Quit
            quit_item = Gtk.MenuItem(label="Quit MashDeck")
            quit_item.connect("activate", lambda w: self._on_quit())
            menu.append(quit_item)

            menu.show_all()
            indicator.set_menu(menu)

            self._indicator = indicator
            self._menu = menu
            self._enable_item = enable_item
            self._status_item = status_item

            return True

        except Exception as e:
            print(f"AppIndicator not available: {e}")
            return super().start()

    def update_enabled(self, enabled: bool):
        """Update enabled state for AppIndicator."""
        self._enabled = enabled
        if hasattr(self, "_enable_item"):
            try:
                import gi
                gi.require_version("Gtk", "3.0")
                from gi.repository import GLib
                GLib.idle_add(lambda: self._enable_item.set_active(enabled))
            except Exception:
                pass

    def update_connected(self, connected: bool):
        """Update connection state for AppIndicator."""
        self._connected = connected
        if hasattr(self, "_status_item"):
            try:
                import gi
                gi.require_version("Gtk", "3.0")
                from gi.repository import GLib
                label = "Connected" if connected else "No controller"
                GLib.idle_add(lambda: self._status_item.set_label(label))
            except Exception:
                pass


def create_tray_icon() -> TrayIcon:
    """Create the appropriate tray icon for the current environment."""
    # Check if we're in a GNOME-like environment that prefers AppIndicator
    desktop = os.environ.get("XDG_CURRENT_DESKTOP", "").lower()

    if "gnome" in desktop or "unity" in desktop:
        try:
            import gi
            gi.require_version("AppIndicator3", "0.1")
            return AppIndicatorTrayIcon()
        except Exception:
            pass

    return TrayIcon()
