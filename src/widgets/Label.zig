//! Text that nobody edits.

const Label = @This();

const std = @import("std");
const draw = @import("../draw.zig");
const geometry = @import("../geometry.zig");
const Paragraph = @import("../text.zig").Paragraph;
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");

widget: Widget,
/// Its own copy. Change it through `setText`.
text: []u8 = &.{},
options: Options,
/// Of `text`, as wide as it was last measured for. Null when it has to be made again.
paragraph: ?Paragraph = null,
made_for: Made = .{},

const Made = struct { width: f32 = 0, size: f32 = 0, scale: f32 = 0 };

/// What it starts with.
pub const Options = struct {
    text: []const u8 = "",
    /// Null for the theme's.
    size: ?f32 = null,
    /// Breaks lines where the space ends. Otherwise only at line breaks.
    wraps: bool = false,
    alignment: Paragraph.Alignment = .left,
    /// Less than 1 for text that matters less: how much of its color shows.
    strength: f32 = 1,
};

pub fn init(self: *Label, ui: *Ui, options: Options) Widget.Error!void {
    self.* = .{ .widget = .init(Label, ui), .options = options };
    self.widget.part = .label;
    self.widget.role = .text;
    try self.setText(options.text);
}

pub fn deinit(self: *Label) void {
    self.forget();
    self.widget.ui.allocator.free(self.text);
}

/// Copies `text`.
pub fn setText(self: *Label, text: []const u8) Widget.Error!void {
    if (std.mem.eql(u8, text, self.text)) return;
    const copy = try self.widget.ui.allocator.dupe(u8, text);
    // What is named after its label, such as a check box, gets the new name too.
    if (self.widget.parent) |parent| if (self.text.len > 0 and parent.name.ptr == self.text.ptr) {
        parent.name = copy;
    };
    self.widget.ui.allocator.free(self.text);
    self.text = copy;
    self.widget.name = copy;
    self.forget();
    self.widget.relayout();
}

/// `setText` from a format string.
pub fn print(self: *Label, comptime format: []const u8, args: anytype) Widget.Error!void {
    const text = try std.fmt.allocPrint(self.widget.ui.allocator, format, args);
    defer self.widget.ui.allocator.free(text);
    try self.setText(text);
}

pub fn measure(self: *Label, space: geometry.Size) Widget.Error!geometry.Size {
    return (try self.shaped(space.width)).size;
}

pub fn arrange(self: *Label, content: geometry.Rect) Widget.Error!void {
    _ = try self.shaped(content.size().width);
}

pub fn paint(self: *Label, list: *draw.List) Widget.Error!void {
    const content = self.widget.contentRect();
    const size = content.size();
    const paragraph = try self.shaped(size.width);
    // A wrapping paragraph is already aligned in all of the width.
    const spare = if (self.options.wraps) 0 else size.width - paragraph.size.width;
    const origin: geometry.Point = .{
        .x = content.min.x + switch (self.options.alignment) {
            .left => 0,
            .center => spare / 2,
            .right => spare,
        },
        .y = content.min.y + (size.height - paragraph.size.height) / 2,
    };
    // What does not fit is cut off.
    const outside = list.clipTo(self.widget.bounds);
    defer list.clip = outside;
    try list.text(paragraph, origin, self.widget.resolvedStyle().text.fade(self.widget.opacity() * self.options.strength));
}

fn shaped(self: *Label, width: f32) Widget.Error!*const Paragraph {
    const ui = self.widget.ui;
    const wanted: Made = .{
        .width = if (self.options.wraps) width else std.math.inf(f32),
        .size = self.options.size orelse ui.theme.metrics.font_size,
        .scale = ui.scale,
    };
    if (self.paragraph != null and std.meta.eql(wanted, self.made_for)) return &self.paragraph.?;
    self.forget();
    self.paragraph = try .init(ui.allocator, self.text, .{
        .font = ui.font,
        .size = wanted.size,
        .scale = wanted.scale,
        .width = wanted.width,
        .alignment = self.options.alignment,
    });
    self.made_for = wanted;
    return &self.paragraph.?;
}

fn forget(self: *Label) void {
    if (self.paragraph) |*paragraph| paragraph.deinit();
    self.paragraph = null;
}
