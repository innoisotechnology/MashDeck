"""
MashDeck Linux - Configuration Window
GTK3-based configuration UI
"""

import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk, GLib, Pango

from typing import Optional, Callable, List, Dict
from models import (
    ControlInput, MappingAction, ActionType, KeyCombo, KeyModifier,
    RadialDirection
)
from config_store import MappingStore, RadialMenuStore, RADIAL_SLOT_COLORS


class MappingRow(Gtk.Box):
    """A row in the mappings list."""

    def __init__(self, input_: ControlInput, action: MappingAction, on_change: Callable):
        super().__init__(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
        self.set_margin_start(12)
        self.set_margin_end(12)
        self.set_margin_top(8)
        self.set_margin_bottom(8)

        self.input = input_
        self.action = action
        self.on_change = on_change

        # Label
        label = Gtk.Label(label=input_.label)
        label.set_xalign(0)
        label.set_width_chars(12)
        label.get_style_context().add_class("dim-label")
        self.pack_start(label, False, False, 0)

        # Action selector
        self.action_combo = Gtk.ComboBoxText()
        self._populate_action_combo()
        self.action_combo.connect("changed", self._on_action_changed)
        self.pack_start(self.action_combo, True, True, 0)

        # Extra config (for combos)
        self.extra_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4)
        self.pack_start(self.extra_box, False, False, 0)

        self._update_extra_config()
        self.show_all()

    def _populate_action_combo(self):
        """Populate the action type dropdown."""
        actions = [
            ("none", "None"),
            ("combo", "Key Combo"),
            ("spaceLeft", "Workspace Left"),
            ("spaceRight", "Workspace Right"),
            ("windowCycle", "Window Cycle"),
            ("toggleEnabled", "Toggle Enable/Disable"),
            ("radialMenu", "Radial Menu"),
            ("command", "Command"),
        ]

        # Add scrollY for the right stick
        if self.input == ControlInput.RIGHT_STICK_Y:
            actions.insert(1, ("scrollY", "Scroll (variable speed)"))

        for value, label in actions:
            self.action_combo.append(value, label)

        # Set current value
        current = self.action.action_type.value
        self.action_combo.set_active_id(current)

    def _on_action_changed(self, combo):
        """Handle action type change."""
        active_id = combo.get_active_id()
        if not active_id:
            return

        if active_id == "combo":
            # Default to Return key
            self.action = MappingAction.combo_action("Return", [])
        elif active_id == "command":
            self.action = MappingAction(ActionType.COMMAND, command="")
        else:
            self.action = MappingAction(ActionType(active_id))

        self._update_extra_config()
        self.on_change(self.input, self.action)

    def _update_extra_config(self):
        """Update extra configuration widgets."""
        # Clear existing
        for child in self.extra_box.get_children():
            child.destroy()

        if self.action.action_type == ActionType.COMBO:
            # Key combo entry
            entry = Gtk.Entry()
            entry.set_placeholder_text("e.g., Ctrl-Tab")
            entry.set_width_chars(20)
            if self.action.combo:
                entry.set_text(self.action.combo.compact_token)
            entry.connect("changed", self._on_combo_changed)
            self.extra_box.pack_start(entry, False, False, 0)

        elif self.action.action_type == ActionType.COMMAND:
            # Command entry
            entry = Gtk.Entry()
            entry.set_placeholder_text("Shell command...")
            entry.set_width_chars(30)
            if self.action.command:
                entry.set_text(self.action.command)
            entry.connect("changed", self._on_command_changed)
            self.extra_box.pack_start(entry, False, False, 0)

        self.extra_box.show_all()

    def _on_combo_changed(self, entry):
        """Handle key combo change."""
        text = entry.get_text()
        combo = KeyCombo.from_compact_token(text)
        if combo:
            self.action = MappingAction(ActionType.COMBO, combo=combo)
            self.on_change(self.input, self.action)

    def _on_command_changed(self, entry):
        """Handle command change."""
        self.action = MappingAction(ActionType.COMMAND, command=entry.get_text())
        self.on_change(self.input, self.action)


class RadialSlotRow(Gtk.Box):
    """A row for configuring a radial menu slot."""

    def __init__(
        self,
        direction: RadialDirection,
        store: RadialMenuStore,
        on_change: Callable
    ):
        super().__init__(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
        self.set_margin_start(12)
        self.set_margin_end(12)
        self.set_margin_top(8)
        self.set_margin_bottom(8)

        self.direction = direction
        self.store = store
        self.on_change = on_change

        # Direction label
        label = Gtk.Label(label=direction.label)
        label.set_xalign(0)
        label.set_width_chars(12)
        label.get_style_context().add_class("dim-label")
        self.pack_start(label, False, False, 0)

        # Custom label entry
        self.label_entry = Gtk.Entry()
        self.label_entry.set_placeholder_text("Label")
        self.label_entry.set_width_chars(12)
        self.label_entry.set_text(store.label(direction))
        self.label_entry.connect("changed", self._on_label_changed)
        self.pack_start(self.label_entry, False, False, 0)

        # Icon entry
        self.icon_entry = Gtk.Entry()
        self.icon_entry.set_placeholder_text("Icon (emoji)")
        self.icon_entry.set_width_chars(6)
        self.icon_entry.set_text(store.icon(direction))
        self.icon_entry.connect("changed", self._on_icon_changed)
        self.pack_start(self.icon_entry, False, False, 0)

        # Action selector
        self.action_combo = Gtk.ComboBoxText()
        self._populate_action_combo()
        self.action_combo.connect("changed", self._on_action_changed)
        self.pack_start(self.action_combo, True, True, 0)

        # Extra config
        self.extra_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4)
        self.pack_start(self.extra_box, False, False, 0)

        self._update_extra_config()
        self.show_all()

    def _populate_action_combo(self):
        """Populate the action dropdown."""
        actions = [
            ("none", "None"),
            ("combo", "Key Combo"),
            ("command", "Command"),
            ("spaceLeft", "Workspace Left"),
            ("spaceRight", "Workspace Right"),
            ("windowCycle", "Window Cycle"),
        ]

        for value, label in actions:
            self.action_combo.append(value, label)

        action = self.store.action(self.direction)
        self.action_combo.set_active_id(action.action_type.value)

    def _on_label_changed(self, entry):
        self.store.set_label(entry.get_text(), self.direction)
        self.on_change()

    def _on_icon_changed(self, entry):
        self.store.set_icon(entry.get_text(), self.direction)
        self.on_change()

    def _on_action_changed(self, combo):
        active_id = combo.get_active_id()
        if not active_id:
            return

        if active_id == "combo":
            action = MappingAction.combo_action("Return", [])
        elif active_id == "command":
            action = MappingAction(ActionType.COMMAND, command="")
        else:
            action = MappingAction(ActionType(active_id))

        self.store.set_action(action, self.direction)
        self._update_extra_config()
        self.on_change()

    def _update_extra_config(self):
        for child in self.extra_box.get_children():
            child.destroy()

        action = self.store.action(self.direction)

        if action.action_type == ActionType.COMBO:
            entry = Gtk.Entry()
            entry.set_placeholder_text("e.g., Ctrl-Tab")
            entry.set_width_chars(20)
            if action.combo:
                entry.set_text(action.combo.compact_token)
            entry.connect("changed", self._on_combo_changed)
            self.extra_box.pack_start(entry, False, False, 0)

        elif action.action_type == ActionType.COMMAND:
            entry = Gtk.Entry()
            entry.set_placeholder_text("Command...")
            entry.set_width_chars(25)
            if action.command:
                entry.set_text(action.command)
            entry.connect("changed", self._on_command_changed)
            self.extra_box.pack_start(entry, False, False, 0)

        self.extra_box.show_all()

    def _on_combo_changed(self, entry):
        text = entry.get_text()
        combo = KeyCombo.from_compact_token(text)
        if combo:
            action = MappingAction(ActionType.COMBO, combo=combo)
            self.store.set_action(action, self.direction)
            self.on_change()

    def _on_command_changed(self, entry):
        action = MappingAction(ActionType.COMMAND, command=entry.get_text())
        self.store.set_action(action, self.direction)
        self.on_change()


class ConfigWindow(Gtk.Window):
    """Main configuration window."""

    def __init__(self, mapping_store: MappingStore, radial_store: RadialMenuStore):
        super().__init__(title="MashDeck Settings")
        self.set_default_size(700, 600)
        self.set_border_width(0)

        self.mapping_store = mapping_store
        self.radial_store = radial_store

        # Apply CSS
        self._apply_css()

        # Header bar
        header = Gtk.HeaderBar()
        header.set_show_close_button(True)
        header.set_title("MashDeck")
        header.set_subtitle("Controller Mapping Settings")
        self.set_titlebar(header)

        # Reset button
        reset_btn = Gtk.Button(label="Reset")
        reset_btn.connect("clicked", self._on_reset)
        header.pack_end(reset_btn)

        # Export/Import buttons
        export_btn = Gtk.Button(label="Export")
        export_btn.connect("clicked", self._on_export)
        header.pack_end(export_btn)

        import_btn = Gtk.Button(label="Import")
        import_btn.connect("clicked", self._on_import)
        header.pack_end(import_btn)

        # Main content with notebook for tabs
        notebook = Gtk.Notebook()
        notebook.set_margin_top(8)

        # Mappings tab
        mappings_page = self._create_mappings_page()
        notebook.append_page(mappings_page, Gtk.Label(label="Mappings"))

        # Radial Menu tab
        radial_page = self._create_radial_page()
        notebook.append_page(radial_page, Gtk.Label(label="Radial Menu"))

        # About tab
        about_page = self._create_about_page()
        notebook.append_page(about_page, Gtk.Label(label="About"))

        self.add(notebook)

    def _apply_css(self):
        """Apply custom CSS styling."""
        css = b"""
        .dim-label {
            color: alpha(@theme_fg_color, 0.7);
        }

        .section-header {
            font-weight: bold;
            font-size: 1.1em;
            margin-top: 16px;
            margin-bottom: 8px;
        }

        .card {
            background: alpha(@theme_bg_color, 0.8);
            border-radius: 8px;
            border: 1px solid alpha(@theme_fg_color, 0.1);
            padding: 12px;
            margin: 8px;
        }
        """
        provider = Gtk.CssProvider()
        provider.load_from_data(css)
        Gtk.StyleContext.add_provider_for_screen(
            Gdk.Screen.get_default(),
            provider,
            Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )

    def _create_mappings_page(self) -> Gtk.Widget:
        """Create the mappings configuration page."""
        scrolled = Gtk.ScrolledWindow()
        scrolled.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)

        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        box.set_margin_start(12)
        box.set_margin_end(12)
        box.set_margin_top(12)
        box.set_margin_bottom(12)

        # Instructions
        instructions = Gtk.Label()
        instructions.set_markup(
            "<span size='small' alpha='70%'>"
            "Configure button-to-action mappings. "
            "Key combos use format: C-S:Tab (Ctrl-Shift-Tab), M:Tab (Super-Tab)"
            "</span>"
        )
        instructions.set_line_wrap(True)
        instructions.set_xalign(0)
        instructions.set_margin_bottom(16)
        box.pack_start(instructions, False, False, 0)

        # Mapping rows
        self.mapping_rows = []
        for input_ in ControlInput:
            action = self.mapping_store.action(input_)
            row = MappingRow(input_, action, self._on_mapping_changed)
            self.mapping_rows.append(row)
            box.pack_start(row, False, False, 0)

            # Add separator
            sep = Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL)
            box.pack_start(sep, False, False, 0)

        scrolled.add(box)
        return scrolled

    def _create_radial_page(self) -> Gtk.Widget:
        """Create the radial menu configuration page."""
        scrolled = Gtk.ScrolledWindow()
        scrolled.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)

        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        box.set_margin_start(12)
        box.set_margin_end(12)
        box.set_margin_top(12)
        box.set_margin_bottom(12)

        # Instructions
        instructions = Gtk.Label()
        instructions.set_markup(
            "<span size='small' alpha='70%'>"
            "Configure the 8-direction radial menu. "
            "Use the left stick to select directions when the radial menu is open."
            "</span>"
        )
        instructions.set_line_wrap(True)
        instructions.set_xalign(0)
        instructions.set_margin_bottom(16)
        box.pack_start(instructions, False, False, 0)

        # Radial slot rows
        self.radial_rows = []
        for direction in RadialDirection:
            row = RadialSlotRow(direction, self.radial_store, self._on_radial_changed)
            self.radial_rows.append(row)
            box.pack_start(row, False, False, 0)

            sep = Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL)
            box.pack_start(sep, False, False, 0)

        scrolled.add(box)
        return scrolled

    def _create_about_page(self) -> Gtk.Widget:
        """Create the about page."""
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=16)
        box.set_halign(Gtk.Align.CENTER)
        box.set_valign(Gtk.Align.CENTER)

        # App name
        title = Gtk.Label()
        title.set_markup("<span size='xx-large' weight='bold'>MashDeck</span>")
        box.pack_start(title, False, False, 0)

        # Version
        version = Gtk.Label(label="Version 0.2.0 (Linux)")
        version.get_style_context().add_class("dim-label")
        box.pack_start(version, False, False, 0)

        # Description
        desc = Gtk.Label(label="Map gamepad inputs to keyboard shortcuts and system actions")
        desc.set_line_wrap(True)
        box.pack_start(desc, False, False, 0)

        # Copyright
        copyright_label = Gtk.Label()
        copyright_label.set_markup(
            "<span size='small' alpha='50%'>"
            "Copyright 2026 Innoiso Technology\n"
            "MIT License"
            "</span>"
        )
        copyright_label.set_justify(Gtk.Justification.CENTER)
        box.pack_start(copyright_label, False, False, 0)

        return box

    def _on_mapping_changed(self, input_: ControlInput, action: MappingAction):
        """Handle mapping change."""
        self.mapping_store.set_action(action, input_)

    def _on_radial_changed(self):
        """Handle radial menu change."""
        # Store already updated by the row
        pass

    def _on_reset(self, button):
        """Reset all mappings to defaults."""
        dialog = Gtk.MessageDialog(
            transient_for=self,
            flags=0,
            message_type=Gtk.MessageType.QUESTION,
            buttons=Gtk.ButtonsType.YES_NO,
            text="Reset to Defaults?"
        )
        dialog.format_secondary_text(
            "This will reset all button mappings and radial menu settings to their defaults."
        )
        response = dialog.run()
        dialog.destroy()

        if response == Gtk.ResponseType.YES:
            self.mapping_store.reset_to_defaults()
            self.radial_store.reset_to_defaults()
            # Refresh UI
            self.destroy()
            new_window = ConfigWindow(self.mapping_store, self.radial_store)
            new_window.show_all()

    def _on_export(self, button):
        """Export mappings to file."""
        dialog = Gtk.FileChooserDialog(
            title="Export Mappings",
            parent=self,
            action=Gtk.FileChooserAction.SAVE,
        )
        dialog.add_buttons(
            Gtk.STOCK_CANCEL, Gtk.ResponseType.CANCEL,
            Gtk.STOCK_SAVE, Gtk.ResponseType.OK
        )
        dialog.set_current_name("mashdeck-mappings.json")

        filter_json = Gtk.FileFilter()
        filter_json.set_name("JSON files")
        filter_json.add_pattern("*.json")
        dialog.add_filter(filter_json)

        response = dialog.run()
        if response == Gtk.ResponseType.OK:
            from pathlib import Path
            path = Path(dialog.get_filename())
            try:
                self.mapping_store.export_mappings(path)
            except Exception as e:
                self._show_error(f"Export failed: {e}")
        dialog.destroy()

    def _on_import(self, button):
        """Import mappings from file."""
        dialog = Gtk.FileChooserDialog(
            title="Import Mappings",
            parent=self,
            action=Gtk.FileChooserAction.OPEN,
        )
        dialog.add_buttons(
            Gtk.STOCK_CANCEL, Gtk.ResponseType.CANCEL,
            Gtk.STOCK_OPEN, Gtk.ResponseType.OK
        )

        filter_json = Gtk.FileFilter()
        filter_json.set_name("JSON files")
        filter_json.add_pattern("*.json")
        dialog.add_filter(filter_json)

        response = dialog.run()
        if response == Gtk.ResponseType.OK:
            from pathlib import Path
            path = Path(dialog.get_filename())
            try:
                mappings = self.mapping_store.load_mappings(path)
                self.mapping_store.set_actions(mappings)
                # Refresh UI
                self.destroy()
                new_window = ConfigWindow(self.mapping_store, self.radial_store)
                new_window.show_all()
            except Exception as e:
                self._show_error(f"Import failed: {e}")
        dialog.destroy()

    def _show_error(self, message: str):
        """Show an error dialog."""
        dialog = Gtk.MessageDialog(
            transient_for=self,
            flags=0,
            message_type=Gtk.MessageType.ERROR,
            buttons=Gtk.ButtonsType.OK,
            text="Error"
        )
        dialog.format_secondary_text(message)
        dialog.run()
        dialog.destroy()


def open_config_window(mapping_store: MappingStore, radial_store: RadialMenuStore):
    """Open the configuration window."""
    window = ConfigWindow(mapping_store, radial_store)
    window.connect("destroy", Gtk.main_quit)
    window.show_all()
    Gtk.main()
