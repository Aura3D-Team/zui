//! Tries the library without a window: builds a small interface, clicks on it, and prints what it would draw.

const std = @import("std");
const zui = @import("zui");

const App = struct {
    clicks: u32 = 0,

    fn click(app: *App) void {
        app.clicks += 1;
    }
};

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout = std.Io.File.stdout().writer(init.io, &buffer);
    const out = &stdout.interface;

    var glyphs: zui.text.GlyphCache = try .init(init.gpa);
    defer glyphs.deinit();
    var ui: zui.Ui = .init(init.gpa, .{ .font = &.builtin, .glyphs = &glyphs });
    defer ui.deinit();
    const panel = try ui.setContent(zui.widgets.Box, .{ .gap = 4, .part = .panel });
    panel.widget.layout().padding = .all(8);
    const row = try panel.widget.add(zui.widgets.Box, .{ .axis = .horizontal, .gap = 4 });
    const left = try row.widget.add(zui.widgets.Button, .{ .name = "Left" });
    const right = try row.widget.add(zui.widgets.Button, .{ .name = "Right" });
    left.widget.layout().width = .{ .fill = 1 };
    right.widget.layout().width = .{ .fill = 2 };

    var app: App = .{};
    _ = try right.clicked.connect(&app, App.click);

    // What a window library would report, turned into zui's own events.
    ui.resize(320, 240, 1);
    const at: zui.event.Pointer = .{ .position = .{ .x = 200, .y = 20 }, .time_ns = 0 };
    for ([_]zui.Event{
        .{ .pointer_move = at }, .{ .pointer_down = at }, .{ .pointer_up = at },
    }) |event| _ = try ui.handle(event);
    try ui.update(1);

    try out.print("right clicked {d} time(s), cursor: {t}\n", .{ app.clicks, ui.output().cursor });
    for ((try ui.paint()).instances.items) |instance| try out.print("{any}\n", .{instance.rect});
    try out.flush();
}
