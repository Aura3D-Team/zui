//! What everything clickable shares: hover, press, the focus ring, and Enter or Space. A widget keeps one as a field
//! and passes its hooks on. See `Button`.

const Control = @This();

const draw = @import("../draw.zig");
const geometry = @import("../geometry.zig");
const Theme = @import("../Theme.zig");
const Transition = @import("../animation.zig").Transition;
const Widget = @import("../Widget.zig");

hover: Transition = .{},
is_pressed: bool = false,
shows_ring: bool = false,

/// For the widget's `init`.
pub fn prepare(widget: *Widget) void {
    widget.is_focusable = true;
    widget.cursor = .pointer;
}

/// `activated` is a click, or Enter or Space. The other two are what the widget's own `event` returns.
pub fn event(self: *Control, widget: *Widget, what: Widget.Event) enum { ignored, handled, activated } {
    switch (what) {
        .pointer_enter, .pointer_leave => {
            self.hover.start(if (what == .pointer_enter) 1 else 0, widget.ui.theme.metrics.hover_seconds);
            widget.animate();
        },
        .pointer_down => |at| {
            if (at.button != .left) return .ignored;
            self.press(widget, true);
            widget.capturePointer();
            widget.takeFocus(.pointer);
            return .handled;
        },
        .pointer_up => |at| {
            if (at.button != .left or !self.is_pressed) return .ignored;
            self.press(widget, false);
            widget.ui.pointer.release(widget);
            // Leaving it before letting go is how people take a click back.
            return if (widget.vtable.hits(widget, at.position)) .activated else .handled;
        },
        .pointer_cancel => self.press(widget, false),
        .focus_in => |reason| self.shows_ring = reason == .keyboard,
        .focus_out => self.shows_ring = false,
        .key_down => |pressed| {
            if (pressed.key != .enter and pressed.key != .space) return .ignored;
            return if (pressed.is_repeat) .handled else .activated;
        },
        else => return .ignored,
    }
    return .handled;
}

/// For the widget's `tick`.
pub fn tick(self: *Control, widget: *Widget, delta_seconds: f32) bool {
    widget.ui.needs_paint = true;
    return self.hover.tick(delta_seconds);
}

/// `area` as a surface in the color of its state, and the focus ring around it. `is_active` says that the widget is on
/// or open, on top of being pressed.
pub fn paint(self: *const Control, widget: *const Widget, area: geometry.Rect, is_active: bool, list: *draw.List) Widget.Error!void {
    const style = widget.resolvedStyle();
    const alpha = widget.opacity();
    const surface = style.surface;
    const fill = if (self.is_pressed or is_active) surface.active else surface.normal.mix(surface.hovered, self.hover.value);
    try list.rect(area, .{
        .fill = fill.fade(alpha),
        .border = style.border.fade(alpha),
        .border_width = style.border_width,
        .radii = .all(style.radius),
    });
    try self.paintRing(area, style, list);
}

/// The frame that shows where the keyboard is. Nothing when the focus came from the pointer.
pub fn paintRing(self: *const Control, area: geometry.Rect, style: Theme.Style, list: *draw.List) Widget.Error!void {
    if (self.shows_ring) try list.rect(area.grow(1), .{
        .border = style.accent,
        .border_width = 1,
        .radii = .all(style.radius + 1),
    });
}

/// The least height of one, so that a column of controls has one rhythm.
pub fn rowHeight(widget: *const Widget) f32 {
    return widget.resolvedStyle().height orelse widget.ui.theme.metrics.row_height;
}

/// For the widget's `insets`: the room its style leaves at the left and right.
pub fn insets(widget: *const Widget) geometry.Thickness {
    var around = widget.spec.padding;
    const padding = widget.resolvedStyle().padding;
    around.left += padding;
    around.right += padding;
    return around;
}

fn press(self: *Control, widget: *Widget, is_pressed: bool) void {
    self.is_pressed = is_pressed;
    widget.ui.needs_paint = true;
}
