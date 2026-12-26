//! A list of actions, to open as a popup: a context menu, or below a button. An item closes it, and so does Escape or a
//! press elsewhere.
//!
//! ```zig
//! const menu = try ui.overlay.open(ui, zui.widgets.Menu, .{}, .{ .anchor = button.widget.bounds, .owner = &button.widget });
//! _ = try (try menu.addItem("Save", "Ctrl+S")).activated.connect(&app, App.save);
//! _ = try menu.addSubmenu("Recent", &app, App.fillRecent); // fn fillRecent(app: *App, menu: *zui.widgets.Menu) void
//! ```

const Menu = @This();

const std = @import("std");
const geometry = @import("../geometry.zig");
const Box = @import("Box.zig");
const Listener = @import("../signal.zig").Listener;
const ScrollView = @import("ScrollView.zig");
const Selectable = @import("Selectable.zig");
const Separator = @import("Separator.zig");
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");

widget: Widget,
/// Moves only while there are more items than fit on the surface.
scroll: *ScrollView,
column: *Box,
/// The item to scroll to once it has its place: see `reveal`.
revealed: ?usize = null,
/// What fills the submenus, by item.
submenus: std.AutoHashMapUnmanaged(*Selectable, Listener(*Menu)) = .empty,

/// Nothing: items are added one by one.
pub const Options = struct {};

pub fn init(self: *Menu, ui: *Ui, _: Options) Widget.Error!void {
    self.* = .{ .widget = .init(Menu, ui), .scroll = undefined, .column = undefined };
    self.widget.part = .popup;
    self.widget.role = .menu;
    self.scroll = try self.widget.add(ScrollView, .{});
    self.scroll.widget.style().surface = .{};
    self.column = try self.scroll.widget.add(Box, .{ .gap = 1 });
}

pub fn deinit(self: *Menu) void {
    self.submenus.deinit(self.widget.ui.allocator);
}

pub fn insets(self: *const Menu) geometry.Thickness {
    return .all(self.widget.resolvedStyle().padding);
}

pub fn measure(self: *Menu, space: geometry.Size) Widget.Error!geometry.Size {
    const items = try self.column.widget.measureIn(.{ .width = space.width, .height = std.math.inf(f32) });
    const is_long = items.height > space.height;
    self.scroll.options.vertical = is_long;
    self.scroll.widget.clips_children = is_long;
    const view = try self.scroll.widget.measureIn(space);
    return .{ .width = view.width, .height = @min(items.height, space.height) };
}

pub fn arrange(self: *Menu, content: geometry.Rect) Widget.Error!void {
    try self.scroll.widget.arrangeIn(content);
    const index = self.revealed orelse return;
    self.revealed = null;
    if (self.column.widget.childAt(index)) |item| self.scroll.scrollTo(item.bounds);
}

/// Scrolls to an item, also right after the menu opened.
pub fn reveal(self: *Menu, index: usize) void {
    self.revealed = index;
    self.widget.relayout();
}

/// `shortcut` is only shown: `Ui.addShortcut` makes it work.
pub fn addItem(self: *Menu, text: []const u8, shortcut: []const u8) Widget.Error!*Selectable {
    const item = try self.column.widget.add(Selectable, .{ .text = text, .detail = shortcut, .part = .menu_item });
    _ = try item.activated.connect(self, choose);
    return item;
}

/// A line between two groups of items.
pub fn addSeparator(self: *Menu) Widget.Error!void {
    const line = try self.column.widget.add(Separator, .{});
    line.widget.layout().margin = .symmetric(0, 3);
}

/// `fill` puts the items into the submenu each time it opens.
pub fn addSubmenu(self: *Menu, text: []const u8, context: anytype, comptime fill: Listener(*Menu).Callback(@TypeOf(context))) Widget.Error!*Selectable {
    const item = try self.column.widget.add(Selectable, .{ .text = text, .detail = ">", .part = .menu_item });
    try self.submenus.put(self.widget.ui.allocator, item, .init(context, fill));
    _ = try item.activated.connect(self, openSubmenu);
    return item;
}

pub fn event(self: *Menu, what: Widget.Event) bool {
    if (what != .key_down) return false;
    const focus = &self.widget.ui.focus;
    const is_moved = switch (what.key_down.key) {
        .down => focus.move(&self.widget, .next),
        .up => focus.move(&self.widget, .previous),
        else => return false,
    };
    if (focus.widget) |item| if (item.parent == &self.column.widget) self.reveal(item.siblingIndex());
    return is_moved;
}

fn choose(self: *Menu, _: *Selectable) void {
    self.widget.ui.overlay.closeChain(&self.widget);
}

fn openSubmenu(self: *Menu, item: *Selectable) void {
    const ui = self.widget.ui;
    const submenu = ui.overlay.open(ui, Menu, .{}, .{
        .anchor = item.widget.bounds,
        .placement = .right,
        .owner = &item.widget,
    }) catch return;
    self.submenus.get(item).?.call(submenu);
}
