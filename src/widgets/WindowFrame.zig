//! The title bar of a window without the system's own: put it above the content. It draws and reports; the app acts,
//! because moving and resizing have to be done by the system, or snapping and tiling break: give `regionAt` to the
//! window library's hit test, such as `SDL_SetWindowHitTest`.

const WindowFrame = @This();

const draw = @import("../draw.zig");
const geometry = @import("../geometry.zig");
const Box = @import("Box.zig");
const Button = @import("Button.zig");
const Label = @import("Label.zig");
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");

widget: Widget,
row: *Box,
title: *Label,
/// Their `clicked` is what the app connects to.
minimize: *Button,
maximize: *Button,
close: *Button,

/// What it starts with.
pub const Options = struct { title: []const u8 = "" };

const height = 34;
const button_width = 46;
/// How far from the edge a press resizes the window, and from a corner in both directions.
const edge_reach = 5;
const corner_reach = 16;

pub fn init(self: *WindowFrame, ui: *Ui, options: Options) Widget.Error!void {
    self.* = .{
        .widget = .init(WindowFrame, ui),
        .row = undefined,
        .title = undefined,
        .minimize = undefined,
        .maximize = undefined,
        .close = undefined,
    };
    self.widget.part = .title_bar;
    self.widget.role = .group;
    self.widget.layout().height = .{ .px = height };
    self.row = try self.widget.add(Box, .{ .axis = .horizontal });
    self.title = try self.row.widget.add(Label, .{ .text = options.title });
    self.title.widget.layout().* = .{ .width = .{ .fill = 1 }, .margin = .symmetric(16, 0) };
    self.minimize = try self.addButton("Minimize", .minimize);
    self.maximize = try self.addButton("Maximize", .maximize);
    self.close = try self.addButton("Close", .close);
    self.close.widget.style().surface = .{ .hovered = .linear(0.65, 0.018, 0.035, 1), .active = .linear(0.43, 0.009, 0.018, 1) };
}

fn addButton(self: *WindowFrame, name: []const u8, sign: Sign.Options) Widget.Error!*Button {
    const button = try self.row.widget.add(Button, .{ .name = name });
    button.widget.layout().width = .{ .px = button_width };
    button.widget.is_focusable = false;
    var surface = button.widget.resolvedStyle().surface;
    surface.normal = .transparent;
    button.widget.style().* = .{ .surface = surface, .radius = 0 };
    _ = try button.widget.add(Sign, sign);
    return button;
}

/// What a button shows, drawn from rectangles: the built-in font has no such signs.
const Sign = struct {
    widget: Widget,
    options: Sign.Options,

    pub const Options = enum { minimize, maximize, close };

    pub fn init(self: *Sign, ui: *Ui, options: Sign.Options) Widget.Error!void {
        self.* = .{ .widget = .init(Sign, ui), .options = options };
    }

    pub fn paint(self: *Sign, list: *draw.List) Widget.Error!void {
        const color = self.widget.resolvedStyle().text;
        const box = self.widget.bounds.centered(.{ .width = 10, .height = 10 });
        switch (self.options) {
            .minimize => try list.rect(box.centered(.{ .width = 10, .height = 1 }), .{ .fill = color }),
            .maximize => try list.rect(box, .{ .border = color, .border_width = 1 }),
            .close => {
                // Both diagonals, a small square at each step.
                const steps = 20;
                for (0..steps + 1) |i| for ([_]f32{ 0, 1 }) |side| {
                    const along = @as(f32, @floatFromInt(i)) / steps * 10;
                    const at: geometry.Point = .{ .x = box.min.x + along, .y = box.min.y + @abs(side * 10 - along) };
                    try list.rect(.fromSize(at.sub(.{ .x = 0.5, .y = 0.5 }), .{ .width = 1, .height = 1 }), .{ .fill = color });
                };
            },
        }
    }
};

pub fn paint(self: *WindowFrame, list: *draw.List) Widget.Error!void {
    try list.rect(self.widget.bounds, .{ .fill = self.widget.resolvedStyle().surface.normal });
}

/// What a press at a place in the window does.
pub const Region = enum {
    /// Belongs to the interface or the app.
    client,
    /// Moves the window. A double click maximizes it.
    title,
    top_left,
    top,
    top_right,
    right,
    bottom_right,
    bottom,
    bottom_left,
    left,
};

/// `point` is in logical pixels. A maximized window or one of a fixed size does not resize.
pub fn regionAt(self: *const WindowFrame, point: geometry.Point, can_resize: bool) Region {
    const ui = self.widget.ui;
    if (can_resize) {
        const right = ui.size.width - point.x;
        const bottom = ui.size.height - point.y;
        if (@min(point.x, point.y, right, bottom) < edge_reach) {
            const is_left = point.x < corner_reach;
            const is_right = right < corner_reach;
            if (point.y < corner_reach) return if (is_left) .top_left else if (is_right) .top_right else .top;
            if (bottom < corner_reach) return if (is_left) .bottom_left else if (is_right) .bottom_right else .bottom;
            return if (is_left) .left else .right;
        }
    }
    const hit = ui.widgetAt(point) orelse return .client;
    const is_title = hit == &self.widget or hit == &self.row.widget or hit == &self.title.widget;
    return if (is_title) .title else .client;
}
