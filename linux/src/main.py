#!/usr/bin/env python3
"""
MashDeck Linux - Main Entry Point
Controller-to-keyboard mapper with system tray interface
"""

import argparse
import signal
import sys
import os
import threading
from pathlib import Path

# Add src directory to path for imports
sys.path.insert(0, str(Path(__file__).parent))

from config_store import MappingStore, RadialMenuStore
from controller_mapper import ControllerMapper
from tray_icon import create_tray_icon


def main():
    parser = argparse.ArgumentParser(
        description="MashDeck - Map gamepad inputs to keyboard shortcuts"
    )
    parser.add_argument(
        "--no-tray",
        action="store_true",
        help="Run without system tray icon"
    )
    parser.add_argument(
        "--debug",
        action="store_true",
        help="Enable debug output"
    )
    parser.add_argument(
        "--config-dir",
        type=str,
        help="Configuration directory (default: ~/.config/mashdeck)"
    )
    parser.add_argument(
        "--open-settings",
        action="store_true",
        help="Open settings window on startup"
    )
    args = parser.parse_args()

    # Configuration directory
    config_dir = Path(args.config_dir) if args.config_dir else None

    # Initialize stores
    mapping_store = MappingStore(config_dir)
    radial_store = RadialMenuStore(config_dir)

    # Create mapper
    mapper = ControllerMapper(
        mapping_store=mapping_store,
        radial_store=radial_store,
        debug=args.debug
    )

    # Shutdown flag
    shutdown_event = threading.Event()

    def shutdown(*args):
        print("\nShutting down...")
        shutdown_event.set()
        mapper.stop()
        sys.exit(0)

    # Handle signals
    signal.signal(signal.SIGINT, shutdown)
    signal.signal(signal.SIGTERM, shutdown)

    # Start mapper
    print("MashDeck Linux v0.2.0")
    print("Starting controller mapper...")

    if not mapper.start():
        print("Failed to start mapper. Make sure you have:")
        print("  1. A gamepad connected")
        print("  2. Read permission on /dev/input/event* devices")
        print("     (Add your user to the 'input' group: sudo usermod -aG input $USER)")
        print("  3. evdev installed: pip install evdev")
        sys.exit(1)

    # System tray
    tray = None
    if not args.no_tray:
        tray = create_tray_icon()

        def on_toggle_enabled():
            mapper.set_enabled(not mapper.is_enabled)

        def on_open_config():
            # Open config window in a new thread to avoid blocking
            def open_config():
                try:
                    import gi
                    gi.require_version("Gtk", "3.0")
                    from gi.repository import Gtk, GLib

                    from config_window import ConfigWindow
                    window = ConfigWindow(mapping_store, radial_store)
                    window.connect("destroy", lambda w: None)  # Don't quit main loop
                    window.show_all()

                    # Use a separate GTK main loop
                    Gtk.main()
                except Exception as e:
                    print(f"Failed to open config window: {e}")

            config_thread = threading.Thread(target=open_config, daemon=True)
            config_thread.start()

        tray.on_quit = shutdown
        tray.on_toggle_enabled = on_toggle_enabled
        tray.on_open_config = on_open_config

        # Update tray when state changes
        mapper.on_enabled_changed = lambda enabled: tray.update_enabled(enabled)
        mapper.on_controllers_changed = lambda devices: tray.update_connected(len(devices) > 0)

        tray.update_connected(len(mapper.gamepad.devices) > 0)
        tray.start()

    # Open settings if requested
    if args.open_settings:
        threading.Thread(target=lambda: on_open_config() if tray else None, daemon=True).start()

    # Main loop
    print("MashDeck is running. Press Ctrl+C to quit.")
    try:
        while not shutdown_event.is_set():
            shutdown_event.wait(1)
    except KeyboardInterrupt:
        shutdown()


if __name__ == "__main__":
    main()
