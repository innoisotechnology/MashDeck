"""
MashDeck Linux - Radial Menu Window
GTK3-based radial menu overlay
"""

import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk, GLib, cairo

import math
from typing import Optional, List
from models import RadialDirection, RadialMenuSlot
from config_store import RadialMenuStore, RADIAL_SLOT_COLORS


class RadialMenuWindow(Gtk.Window):
    """Transparent overlay window for the radial menu."""

    def __init__(self, store: RadialMenuStore):
        super().__init__(type=Gtk.WindowType.POPUP)

        self.store = store
        self.selected_direction: Optional[RadialDirection] = None
        self.animation_progress = 0.0
        self.selection_pulse = 0.0

        # Window setup
        self.set_app_paintable(True)
        self.set_decorated(False)
        self.set_skip_taskbar_hint(True)
        self.set_skip_pager_hint(True)
        self.set_keep_above(True)
        self.set_accept_focus(False)

        # Size
        self.set_default_size(420, 420)

        # Enable transparency
        screen = self.get_screen()
        visual = screen.get_rgba_visual()
        if visual:
            self.set_visual(visual)

        # Drawing
        self.connect("draw", self._on_draw)

        # Animation timer
        self._animation_source = None

    def show_menu(self):
        """Show the radial menu."""
        self.animation_progress = 0.0
        self.selection_pulse = 0.0
        self.selected_direction = None

        # Center on screen
        display = Gdk.Display.get_default()
        monitor = display.get_primary_monitor()
        if monitor:
            geometry = monitor.get_geometry()
            scale = monitor.get_scale_factor()
            x = geometry.x + (geometry.width - 420) // 2
            y = geometry.y + (geometry.height - 420) // 2
            self.move(x, y)

        self.show_all()
        self._start_animation()

    def hide_menu(self):
        """Hide the radial menu."""
        self._stop_animation()
        self.hide()

    def set_direction(self, direction: Optional[RadialDirection]):
        """Set the currently selected direction."""
        if direction != self.selected_direction:
            self.selected_direction = direction
            self.selection_pulse = 0.0
            self.queue_draw()

    def _start_animation(self):
        """Start the animation loop."""
        self._animation_source = GLib.timeout_add(16, self._animate)  # ~60fps

    def _stop_animation(self):
        """Stop the animation loop."""
        if self._animation_source:
            GLib.source_remove(self._animation_source)
            self._animation_source = None

    def _animate(self) -> bool:
        """Animation tick."""
        # Ease in animation
        target = 1.0
        self.animation_progress += (target - self.animation_progress) * 0.15

        # Pulse animation for selection
        if self.selected_direction is not None:
            self.selection_pulse += 0.08

        self.queue_draw()

        # Continue animation while visible
        return self.get_visible()

    def _on_draw(self, widget, ctx: cairo.Context):
        """Draw the radial menu."""
        width = self.get_allocated_width()
        height = self.get_allocated_height()
        center_x = width / 2
        center_y = height / 2
        size = min(width, height)
        outer_radius = size * 0.42
        inner_radius = size * 0.15

        # Clear background
        ctx.set_operator(cairo.OPERATOR_CLEAR)
        ctx.paint()
        ctx.set_operator(cairo.OPERATOR_OVER)

        slots = self.store.slots()

        # Draw background circle
        self._draw_background(ctx, center_x, center_y, outer_radius)

        # Draw segments
        for i, slot in enumerate(slots):
            self._draw_segment(ctx, slot, i, center_x, center_y, inner_radius, outer_radius)

        # Draw center hub
        self._draw_center_hub(ctx, center_x, center_y, inner_radius)

        # Draw selection indicator
        if self.selected_direction is not None:
            self._draw_selection_indicator(ctx, center_x, center_y, outer_radius)

    def _draw_background(self, ctx, cx, cy, radius):
        """Draw the background circle."""
        scale = self.animation_progress

        # Shadow/glow
        gradient = cairo.RadialGradient(cx, cy, radius * 0.9, cx, cy, radius + 20 * scale)
        gradient.add_color_stop_rgba(0, 0, 0, 0, 0)
        gradient.add_color_stop_rgba(1, 0, 0, 0, 0.15 * scale)
        ctx.set_source(gradient)
        ctx.arc(cx, cy, radius + 20, 0, 2 * math.pi)
        ctx.fill()

        # Glass background
        ctx.arc(cx, cy, radius + 8, 0, 2 * math.pi)
        ctx.set_source_rgba(0.12, 0.12, 0.12, 0.92 * scale)
        ctx.fill()

        # Border
        ctx.arc(cx, cy, radius + 8, 0, 2 * math.pi)
        ctx.set_source_rgba(1, 1, 1, 0.15 * scale)
        ctx.set_line_width(0.5)
        ctx.stroke()

    def _draw_segment(self, ctx, slot: RadialMenuSlot, index: int, cx, cy, inner_r, outer_r):
        """Draw a single segment."""
        is_selected = slot.direction == self.selected_direction
        segment_angle = math.pi / 4
        gap_angle = 2 / outer_r
        start_angle = slot.direction.angle_radians - segment_angle / 2 + gap_angle
        end_angle = slot.direction.angle_radians + segment_angle / 2 - gap_angle

        scale = self.animation_progress
        selection_scale = 1.0 + math.sin(self.selection_pulse) * 0.015 if is_selected else 1.0
        total_scale = scale * selection_scale

        scaled_outer = inner_r + (outer_r - inner_r) * total_scale
        scaled_inner = inner_r * total_scale

        # Get color
        color_hex = slot.color or RADIAL_SLOT_COLORS[index % len(RADIAL_SLOT_COLORS)]
        r, g, b = self._hex_to_rgb(color_hex)

        # Draw segment path
        ctx.new_path()
        ctx.arc(cx, cy, scaled_outer, start_angle, end_angle)
        ctx.arc_negative(cx, cy, scaled_inner, end_angle, start_angle)
        ctx.close_path()

        # Fill with tinted glass
        fill_alpha = 0.35 if is_selected else 0.18
        ctx.set_source_rgba(r, g, b, fill_alpha * scale)
        ctx.fill_preserve()

        # Border
        border_alpha = 0.6 if is_selected else 0.15
        if is_selected:
            ctx.set_source_rgba(r, g, b, border_alpha * scale)
            ctx.set_line_width(1.5)
        else:
            ctx.set_source_rgba(1, 1, 1, border_alpha * scale)
            ctx.set_line_width(0.5)
        ctx.stroke()

        # Draw content (icon and label)
        content_radius = (scaled_inner + scaled_outer) / 2
        content_x = cx + math.cos(slot.direction.angle_radians) * content_radius
        content_y = cy + math.sin(slot.direction.angle_radians) * content_radius

        self._draw_slot_content(ctx, slot, content_x, content_y, is_selected, scale)

    def _draw_slot_content(self, ctx, slot: RadialMenuSlot, x, y, is_selected, alpha):
        """Draw the icon and label for a slot."""
        # Icon
        icon = slot.icon.strip()
        if icon:
            ctx.select_font_face("Sans", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_NORMAL)
            ctx.set_font_size(22)
            extents = ctx.text_extents(icon)
            ctx.move_to(x - extents.width / 2, y + 8)
            ctx.set_source_rgba(1, 1, 1, alpha)
            ctx.show_text(icon)

        # Label
        label = slot.display_label
        ctx.select_font_face("Sans", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_NORMAL)
        ctx.set_font_size(10)
        extents = ctx.text_extents(label)
        ctx.move_to(x - extents.width / 2, y - 8)
        ctx.set_source_rgba(1, 1, 1, alpha * 0.9)
        ctx.show_text(label)

    def _draw_center_hub(self, ctx, cx, cy, radius):
        """Draw the center hub."""
        scale = self.animation_progress
        scaled_radius = radius * scale

        # Fill
        ctx.arc(cx, cy, scaled_radius, 0, 2 * math.pi)
        ctx.set_source_rgba(0.18, 0.18, 0.18, 0.95 * scale)
        ctx.fill()

        # Border
        ctx.arc(cx, cy, scaled_radius, 0, 2 * math.pi)
        ctx.set_source_rgba(1, 1, 1, 0.2 * scale)
        ctx.set_line_width(0.5)
        ctx.stroke()

        # Center text
        title = self.selected_direction.label if self.selected_direction else "Select"
        ctx.select_font_face("Sans", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
        ctx.set_font_size(11)
        extents = ctx.text_extents(title)
        ctx.move_to(cx - extents.width / 2, cy + extents.height / 2)

        if self.selected_direction:
            # Accent color when selected
            ctx.set_source_rgba(0.2, 0.6, 1.0, scale)
        else:
            ctx.set_source_rgba(0.7, 0.7, 0.7, scale)
        ctx.show_text(title)

    def _draw_selection_indicator(self, ctx, cx, cy, outer_radius):
        """Draw the selection indicator dot."""
        if not self.selected_direction:
            return

        angle = self.selected_direction.angle_radians
        indicator_radius = outer_radius + 12

        x = cx + math.cos(angle) * indicator_radius
        y = cy + math.sin(angle) * indicator_radius

        # Pulse
        pulse_scale = 1.0 + math.sin(self.selection_pulse * 1.5) * 0.08

        # Glow
        ctx.arc(x, y, 8 * pulse_scale, 0, 2 * math.pi)
        ctx.set_source_rgba(0.2, 0.6, 1.0, 0.25)
        ctx.fill()

        # Dot
        ctx.arc(x, y, 5, 0, 2 * math.pi)
        ctx.set_source_rgba(0.2, 0.6, 1.0, 1.0)
        ctx.fill()

        # Highlight
        ctx.arc(x - 1, y - 1, 2, 0, 2 * math.pi)
        ctx.set_source_rgba(1, 1, 1, 0.5)
        ctx.fill()

    @staticmethod
    def _hex_to_rgb(hex_color: str) -> tuple:
        """Convert hex color to RGB tuple (0-1 range)."""
        hex_color = hex_color.lstrip("#")
        if len(hex_color) != 6:
            return (0.5, 0.5, 0.5)
        r = int(hex_color[0:2], 16) / 255
        g = int(hex_color[2:4], 16) / 255
        b = int(hex_color[4:6], 16) / 255
        return (r, g, b)


class RadialMenuController:
    """Controls the radial menu display."""

    def __init__(self, store: RadialMenuStore):
        self.store = store
        self._window: Optional[RadialMenuWindow] = None
        self._is_visible = False

    @property
    def is_visible(self) -> bool:
        return self._is_visible

    def _ensure_window(self):
        """Ensure the window is created."""
        if self._window is None:
            self._window = RadialMenuWindow(self.store)

    def show(self):
        """Show the radial menu."""
        self._ensure_window()
        self._window.show_menu()
        self._is_visible = True

    def hide(self):
        """Hide the radial menu."""
        if self._window:
            self._window.hide_menu()
        self._is_visible = False

    def toggle(self):
        """Toggle the radial menu visibility."""
        if self._is_visible:
            self.hide()
        else:
            self.show()

    def update_direction(self, x: float, y: float, deadzone: float = 0.35):
        """Update the selected direction based on stick input."""
        if not self._is_visible or not self._window:
            return

        magnitude = math.sqrt(x * x + y * y)
        if magnitude < deadzone:
            return

        direction = RadialDirection.from_coordinates(x, y)
        self._window.set_direction(direction)

    def get_selected_direction(self) -> Optional[RadialDirection]:
        """Get the currently selected direction."""
        if self._window:
            return self._window.selected_direction
        return None
