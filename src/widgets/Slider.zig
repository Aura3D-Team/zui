//! Picks a number by dragging, or with the arrow keys, Home and End.

const Slider = @This();

const std = @import("std");
const draw = @import("../draw.zig");
const geometry = @import("../geometry.zig");
const Control = @import("Control.zig");
const Property = @import("../property.zig").Property;
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");
const Rect = geometry.Rect;

widget: Widget,
control: Control = .{},
value: Property(f32),
/// Change it only before the value matters: it is not clamped again.
options: Options,

/// What it starts with, and its range.
pub const Options = struct {
    value: f32 = 0,
    min: f32 = 0,
    max: f32 = 1,
    /// 0 for any value.
    step: f32 = 0,
    /// What a screen reader says. Not copied.
    name: []const u8 = "",
};

pub fn init(self: *Slider, ui: *Ui, options: Options) Widget.Error!void {
    std.debug.assert(options.min < options.max);
    self.* = .{ .widget = .init(Slider, ui), .value = .init(ui.allocator, options.value), .options = options };
    self.widget.part = .slider;
    self.widget.role = .slider;
    self.widget.name = options.name;
    Control.prepare(&self.widget);
    _ = try self.value.changed.connect(self, repaint);
}

pub fn deinit(self: *Slider) void {
    self.value.deinit();
}

pub fn measure(self: *Slider, _: geometry.Size) Widget.Error!geometry.Size {
    const row = Control.rowHeight(&self.widget);
    return .{ .width = 4 * row, .height = row };
}

pub fn event(self: *Slider, what: Widget.Event) bool {
    if (what == .key_down) {
        const range = self.options.max - self.options.min;
        const step = if (self.options.step > 0) self.options.step else range / 50;
        self.set(switch (what.key_down.key) {
            .left, .down => self.value.value - step,
            .right, .up => self.value.value + step,
            .home => self.options.min,
            .end => self.options.max,
            else => return false,
        });
        return true;
    }
    if (self.control.event(&self.widget, what) == .ignored and what != .pointer_move) return false;
    if (self.control.is_pressed) switch (what) {
        // From the place, not from how far it moved: that would drift.
        .pointer_down, .pointer_move => |at| {
            const track = self.trackRect();
            const along = (at.position.x - track.min.x) / @max(1, track.size().width);
            self.set(std.math.lerp(self.options.min, self.options.max, along));
        },
        else => {},
    };
    return what != .pointer_move or self.control.is_pressed;
}

pub fn tick(self: *Slider, delta_seconds: f32) bool {
    return self.control.tick(&self.widget, delta_seconds);
}

pub fn paint(self: *Slider, list: *draw.List) Widget.Error!void {
    const style = self.widget.resolvedStyle();
    const alpha = self.widget.opacity();
    const track = self.trackRect();
    const radius = track.size().height / 2;
    try list.rect(track, .{
        .fill = style.surface.normal.mix(style.surface.hovered, self.control.hover.value).fade(alpha),
        .radii = .all(radius),
    });
    const range = self.options.max - self.options.min;
    const share = std.math.clamp((self.value.value - self.options.min) / range, 0, 1);
    var filled = track;
    filled.max.x = track.min.x + track.size().width * share;
    try list.rect(filled, .{ .fill = style.accent.fade(alpha), .radii = .all(radius) });

    const side = Control.rowHeight(&self.widget);
    const knob: Rect = .fromSize(.{ .x = filled.max.x - side / 2, .y = track.center().y - side / 2 }, .{ .width = side, .height = side });
    try list.rect(knob, .{ .fill = style.accent.fade(alpha), .radii = .all(side / 2) });
    try self.control.paintRing(knob, .{ .accent = style.text, .radius = side / 2 }, list);
}

fn trackRect(self: *const Slider) Rect {
    const row = Control.rowHeight(&self.widget);
    const content = self.widget.contentRect();
    // The knob reaches over both ends by half of itself.
    return content.centered(.{ .width = @max(0, content.size().width - row), .height = row / 4 });
}

fn set(self: *Slider, wanted: f32) void {
    const options = self.options;
    var value = wanted;
    if (options.step > 0) value = options.min + @round((value - options.min) / options.step) * options.step;
    self.value.set(std.math.clamp(value, options.min, options.max));
}

fn repaint(self: *Slider, _: f32) void {
    self.widget.ui.needs_paint = true;
}
