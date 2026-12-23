//! Shows how much of a task is done, from 0 to 1.

const ProgressBar = @This();

const std = @import("std");
const draw = @import("../draw.zig");
const geometry = @import("../geometry.zig");
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");

widget: Widget,
/// Change it through `set`.
value: f32,

/// What it starts with.
pub const Options = struct {
    value: f32 = 0,
    /// What a screen reader says. Not copied.
    name: []const u8 = "",
};

pub fn init(self: *ProgressBar, ui: *Ui, options: Options) Widget.Error!void {
    self.* = .{ .widget = .init(ProgressBar, ui), .value = options.value };
    self.widget.part = .progress_bar;
    self.widget.role = .progress_bar;
    self.widget.name = options.name;
}

/// From 0 to 1.
pub fn set(self: *ProgressBar, value: f32) void {
    if (self.value == value) return;
    self.value = value;
    self.widget.ui.needs_paint = true;
}

pub fn measure(self: *ProgressBar, _: geometry.Size) Widget.Error!geometry.Size {
    return .{ .height = self.widget.ui.theme.metrics.row_height * 0.35 };
}

pub fn paint(self: *ProgressBar, list: *draw.List) Widget.Error!void {
    const style = self.widget.resolvedStyle();
    const alpha = self.widget.opacity();
    var bar = self.widget.contentRect();
    try list.rect(bar, .{ .fill = style.surface.normal.fade(alpha), .radii = .all(style.radius) });
    bar.max.x = bar.min.x + bar.size().width * std.math.clamp(self.value, 0, 1);
    try list.rect(bar, .{ .fill = style.accent.fade(alpha), .radii = .all(style.radius) });
}
