//! Behavior tests: send events, then check signals and state. No window needed. Tests here are the paths where widgets
//! come and go under the pointer or the keyboard, which is where toolkits break.

const std = @import("std");
const zui = @import("zui");
const widgets = zui.widgets;

const Bench = struct {
    glyphs: zui.text.GlyphCache,
    ui: zui.Ui,

    /// In place: widgets point to `ui`.
    fn init(self: *Bench) !*widgets.Box {
        self.glyphs = try .init(std.testing.allocator);
        errdefer self.glyphs.deinit();
        self.ui = .init(std.testing.allocator, .{ .font = &.builtin, .glyphs = &self.glyphs });
        errdefer self.ui.deinit();
        self.ui.resize(400, 300, 1);
        return self.ui.setContent(widgets.Box, .{});
    }

    fn deinit(self: *Bench) void {
        self.ui.deinit();
        self.glyphs.deinit();
    }

    fn click(self: *Bench, widget: *zui.Widget) !void {
        try self.ui.update(0.5);
        const at: zui.event.Pointer = .{ .position = widget.bounds.center(), .time_ns = 0 };
        for ([_]zui.Event{ .{ .pointer_move = at }, .{ .pointer_down = at }, .{ .pointer_up = at } }) |event| _ = try self.ui.handle(event);
        try self.ui.update(0.5);
        _ = try self.ui.paint();
    }

    fn press(self: *Bench, key: zui.event.Key, modifiers: zui.event.Modifiers) !bool {
        defer _ = self.ui.paint() catch {};
        return self.ui.handle(.{ .key_down = .{ .key = key, .modifiers = modifiers } });
    }
};

// Worth most in `zig build test-leaks`, where each step of each `init` fails once.
test "a widget comes with all its parts or leaves none" {
    var bench: Bench = undefined;
    const root = try bench.init();
    defer bench.deinit();
    _ = try root.widget.add(widgets.Button, .{ .text = "Save" });
    _ = try root.widget.add(widgets.CheckBox, .{ .text = "Wireframe" });
    _ = try root.widget.add(widgets.Disclosure, .{ .title = "Lights" });
    _ = try root.widget.add(widgets.Dropdown, .{ .items = &.{ "a", "b" }, .selected = 0 });
    _ = try root.widget.add(widgets.Menu, .{});
    _ = try root.widget.add(widgets.RadioGroup, .{ .items = &.{ "a", "b" } });
    _ = try root.widget.add(widgets.Selectable, .{ .text = "Copy", .detail = "Ctrl+C" });
    _ = try root.widget.add(widgets.Slider, .{});
    _ = try root.widget.add(widgets.TabView, .{});
    _ = try root.widget.add(widgets.TextField, .{ .text = "name" });
    _ = try root.widget.add(widgets.WindowFrame, .{ .title = "Editor" });
    try bench.ui.update(0);
    _ = try bench.ui.paint();
}

test "a dropdown opens, moves by keys, takes and closes" {
    var bench: Bench = undefined;
    const root = try bench.init();
    defer bench.deinit();
    const dropdown = try root.widget.add(widgets.Dropdown, .{ .items = &.{ "a", "b", "c" } });
    try bench.click(&dropdown.widget);
    try std.testing.expect(dropdown.list != null);
    try std.testing.expect(try bench.press(.down, .{}));
    try std.testing.expect(try bench.press(.enter, .{}));
    try std.testing.expectEqual(1, dropdown.selected.value);
    try std.testing.expectEqual(null, dropdown.list);

    try bench.click(&dropdown.widget);
    const list = dropdown.list orelse return error.TestUnexpectedResult;
    try bench.click(list.column.widget.childAt(2).?);
    try std.testing.expectEqual(2, dropdown.selected.value);
    // A second click on it only closes the list.
    try bench.click(&dropdown.widget);
    try bench.click(&dropdown.widget);
    try std.testing.expectEqual(null, dropdown.list);
    // The list goes with its owner.
    try bench.click(&dropdown.widget);
    dropdown.widget.remove();
    try std.testing.expectEqual(0, bench.ui.overlay.entries.items.len);
}

test "an item of a submenu closes the whole menu, and the focus goes back" {
    var bench: Bench = undefined;
    const root = try bench.init();
    defer bench.deinit();
    const button = try root.widget.add(widgets.Button, .{ .text = "Menu" });
    try bench.click(&button.widget);
    const menu = try bench.ui.overlay.open(&bench.ui, widgets.Menu, .{}, .{ .anchor = button.widget.bounds, .owner = &button.widget });
    const recent = try menu.addSubmenu("Recent", &bench, struct {
        fn fill(_: *Bench, submenu: *widgets.Menu) void {
            _ = submenu.addItem("castle.glb", "") catch return;
        }
    }.fill);
    try bench.click(&recent.widget);
    try std.testing.expectEqual(2, bench.ui.overlay.entries.items.len);
    const submenu = bench.ui.overlay.entries.items[1].widget.as(widgets.Menu);
    try bench.click(submenu.column.widget.first_child orelse return error.TestUnexpectedResult);
    try std.testing.expectEqual(0, bench.ui.overlay.entries.items.len);
    try std.testing.expect(button.widget.hasFocus());
}

test "a dialog keeps clicks and Tab to itself, and may close from its own button" {
    var bench: Bench = undefined;
    const root = try bench.init();
    defer bench.deinit();
    const behind = try root.widget.add(widgets.CheckBox, .{ .text = "behind" });
    const dialog = try bench.ui.overlay.open(&bench.ui, widgets.Box, .{ .part = .popup }, .{ .placement = .center, .is_modal = true });
    const close = try dialog.widget.add(widgets.Button, .{ .text = "Close" });
    _ = try close.clicked.connect(&dialog.widget, zui.Widget.remove);
    try bench.click(&behind.widget);
    try std.testing.expect(!behind.checked.value);
    _ = try bench.press(.tab, .{});
    try std.testing.expect(close.widget.hasFocus());
    try bench.click(&close.widget);
    try bench.click(&behind.widget);
    try std.testing.expect(behind.checked.value);
}

test "a text field types, selects and undoes" {
    var bench: Bench = undefined;
    const root = try bench.init();
    defer bench.deinit();
    const field = try root.widget.add(widgets.TextField, .{ .text = "one two", .is_password = true });
    try bench.click(&field.widget);
    _ = try bench.press(.end, .{});
    _ = try bench.press(.left, .{ .ctrl = true, .shift = true });
    try std.testing.expectEqualStrings("two", field.edit.selected());
    _ = try bench.ui.handle(.{ .text = "três" });
    try std.testing.expectEqualStrings("one três", field.text());
    _ = try bench.press(.z, .{ .ctrl = true });
    try std.testing.expectEqualStrings("one two", field.text());
    try std.testing.expect(bench.ui.output().text_input != null);
}

test "a scroll view stops at its end and takes a finger from a button" {
    var bench: Bench = undefined;
    const root = try bench.init();
    defer bench.deinit();
    const scroll = try root.widget.add(widgets.ScrollView, .{});
    scroll.widget.layout().height = .{ .fill = 1 };
    const rows = try scroll.widget.add(widgets.Box, .{});
    var clicks: Counter = .{};
    for (0..40) |_| _ = try (try rows.widget.add(widgets.Button, .{ .text = "row" })).clicked.connect(&clicks, Counter.add);
    try bench.ui.update(0);

    const place: zui.geometry.Point = .{ .x = 50, .y = 200 };
    try std.testing.expect(try bench.ui.handle(.{ .wheel = .{ .position = place, .delta = .{ .x = 0, .y = 1000 } } }));
    try bench.ui.update(1);
    try std.testing.expectEqual(300, rows.widget.bounds.max.y);
    try std.testing.expect(!try bench.ui.handle(.{ .wheel = .{ .position = place, .delta = .{ .x = 0, .y = 1 } } }));

    const before = rows.widget.bounds.min.y;
    var finger: zui.event.Pointer = .{ .position = place, .time_ns = 0, .kind = .touch };
    _ = try bench.ui.handle(.{ .pointer_down = finger });
    for (1..11) |step| {
        finger.position.y += 10;
        finger.time_ns = step * 100 * std.time.ns_per_ms;
        _ = try bench.ui.handle(.{ .pointer_move = finger });
    }
    _ = try bench.ui.handle(.{ .pointer_up = finger });
    try bench.ui.update(0);
    // The first step only told a drag from a press.
    try std.testing.expectEqual(before + 90, rows.widget.bounds.min.y);
    try std.testing.expectEqual(0, clicks.count);
}

const Counter = struct {
    count: u32 = 0,
    fn add(self: *Counter) void {
        self.count += 1;
    }
};

test "a layout that skips what did not change places everything like a full one" {
    var bench: Bench = undefined;
    const root = try bench.init();
    defer bench.deinit();
    const ui = &bench.ui;
    const scroll = try root.widget.add(widgets.ScrollView, .{});
    scroll.widget.layout().height = .{ .fill = 1 };
    const list = try scroll.widget.add(widgets.Box, .{ .gap = 2 });
    const grid = try root.widget.add(widgets.Grid, .{ .columns = &.{ .auto, .{ .fill = 1 } }, .gap = 4 });
    const tabs = try root.widget.add(widgets.TabView, .{});
    var labels: [6]*widgets.Label = undefined;
    for (&labels, 0..) |*label, i| {
        const row = try list.widget.add(widgets.Box, .{ .axis = .horizontal });
        const parent = if (i < 3) &row.widget else if (i < 5) &grid.widget else &(try tabs.addTab("one")).widget;
        label.* = try parent.add(widgets.Label, .{ .text = "text", .wraps = i % 2 == 0 });
        if (i == 4) label.*.widget.layout().cell = .{ .column = 1 };
        if (i == 1) label.*.widget.layout().* = .{ .width = .{ .percent = 50 }, .horizontal = .end };
    }
    _ = try tabs.addTab("two");
    const group = try list.widget.add(widgets.Disclosure, .{ .title = "more", .is_expanded = true });
    _ = try group.content.widget.add(widgets.Button, .{ .text = "inside" });

    var random: std.Random.DefaultPrng = .init(3);
    const rng = random.random();
    for (0..30) |_| {
        for (0..rng.intRangeAtMost(usize, 1, 2)) |_| {
            const label = labels[rng.uintLessThan(usize, labels.len)];
            switch (rng.uintLessThan(u8, 10)) {
                0, 1 => try label.setText("some words that need room to wrap"[0..rng.uintLessThan(usize, 33)]),
                2 => label.widget.setVisibility(rng.enumValue(zui.Widget.Visibility)),
                3 => label.widget.layout().margin = .all(@floatFromInt(rng.uintLessThan(u8, 9))),
                4 => list.widget.childAt(rng.uintLessThan(usize, 3)).?.layout().height = if (rng.boolean()) .auto else .{ .px = 30 },
                5 => group.expanded.set(!group.expanded.value),
                6 => tabs.current.set(rng.uintLessThan(usize, 2)),
                7 => ui.resize(rng.intRangeAtMost(u32, 60, 400), rng.intRangeAtMost(u32, 60, 300), if (rng.boolean()) 1 else 1.5),
                8 => _ = try ui.handle(.{ .wheel = .{ .position = scroll.widget.bounds.center(), .delta = .{ .y = if (rng.boolean()) 1 else -1 } } }),
                else => if (group.content.widget.childAt(1)) |last| last.remove() else {
                    _ = try group.content.widget.add(widgets.CheckBox, .{ .text = "new" });
                },
            }
        }
        try ui.update(1);
        var skipped: [64]zui.geometry.Rect = undefined;
        const count = boundsOf(&root.widget, &skipped, 0);
        ui.epoch += 1;
        ui.needs_layout = true;
        try ui.update(0);
        var full: [64]zui.geometry.Rect = undefined;
        try std.testing.expectEqual(count, boundsOf(&root.widget, &full, 0));
        try std.testing.expectEqualSlices(zui.geometry.Rect, full[0..count], skipped[0..count]);
    }
}

/// Of a widget and all in it, from `at` on. Returns where it stopped.
fn boundsOf(widget: *const zui.Widget, out: []zui.geometry.Rect, at: usize) usize {
    if (widget.visibility == .collapsed) return at;
    out[at] = widget.bounds;
    var end = at + 1;
    var node = widget.first_child;
    while (node) |child| : (node = child.next) end = boundsOf(child, out, end);
    return end;
}
