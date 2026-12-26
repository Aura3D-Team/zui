//! The layer above everything: menus, lists and dialogs. It puts a widget next to an anchor and in front of the content,
//! and closes it on Escape or a press elsewhere.
//!
//! ```zig
//! const menu = try ui.overlay.open(&ui, zui.widgets.Menu, .{}, .{ .anchor = button.widget.bounds, .owner = &button.widget });
//! ```
//!
//! `Widget.remove` closes a popup, and those that were opened from inside it.

const Overlay = @This();

const std = @import("std");
const geometry = @import("geometry.zig");
const Listener = @import("signal.zig").Listener;
// lint: allow(import_cycle) one part of `Ui`, that adds widgets to it
const Ui = @import("Ui.zig");
const Widget = @import("Widget.zig");
const Point = geometry.Point;
const Rect = geometry.Rect;

/// From the back to the front.
entries: std.ArrayList(Entry) = .empty,

const Entry = struct {
    /// The root of a tree of its own.
    widget: *Widget,
    popup: Popup,
    /// Had the focus before.
    restore: ?*Widget = null,
    /// Not placed yet, and so without the focus.
    is_new: bool = true,
};

/// Where a popup goes, and how it behaves.
pub const Popup = struct {
    /// What it belongs next to, in logical pixels. An empty rectangle is a point, as for a context menu.
    anchor: Rect = .{},
    placement: Placement = .below,
    /// Nothing behind it can be used while it is open.
    is_modal: bool = false,
    /// Escape and a press elsewhere close it.
    is_dismissible: bool = true,
    /// The keyboard goes to its first widget that wants it, and back when it closes.
    takes_focus: bool = true,
    /// It was opened from here, and goes when this goes.
    owner: ?*Widget = null,
    closed: ?Listener(void) = null,
};

/// Flips to the other side when there is no room, and moves to stay on the surface.
pub const Placement = enum { below, above, right, left, center };

pub fn deinit(self: *Overlay, ui: *Ui) void {
    while (self.entries.getLastOrNull()) |entry| entry.widget.remove();
    self.entries.deinit(ui.allocator);
}

/// Makes a `W` and shows it in front of the others. Close it with `Widget.remove`.
pub fn open(self: *Overlay, ui: *Ui, comptime W: type, options: W.Options, popup: Popup) Widget.Error!*W {
    try self.entries.ensureUnusedCapacity(ui.allocator, 1);
    const new = try ui.create(W, options);
    self.entries.appendAssumeCapacity(.{ .widget = &new.widget, .popup = popup });
    ui.needs_layout = true;
    return new;
}

/// The index in `entries` of the popup with this root. Null when it is not open.
pub fn find(self: *const Overlay, root: *const Widget) ?usize {
    for (self.entries.items, 0..) |entry, i| if (entry.widget == root) return i;
    return null;
}

/// Closes the popup `member` is in, and the menus it was opened from: what a menu does once an item is chosen. A dialog
/// with a dropdown in it stays.
pub fn closeChain(self: *Overlay, member: *Widget) void {
    var first: ?*Widget = null;
    var node: ?*Widget = member;
    while (node) |inside| {
        const entry = for (self.entries.items) |entry| {
            if (entry.widget.contains(inside)) break entry;
        } else break;
        if (first != null and entry.widget.role != .menu) break;
        first = entry.widget;
        node = entry.popup.owner;
    }
    if (first) |widget| widget.remove();
}

/// Closes what a press at `point` is outside of. True when that was all the press did.
pub fn dismissOutside(self: *Overlay, point: Point) bool {
    var is_dismissed = false;
    while (self.entries.getLastOrNull()) |entry| {
        if (entry.widget.bounds.contains(point)) return false;
        if (entry.popup.is_modal or !entry.popup.is_dismissible) break;
        entry.widget.remove();
        is_dismissed = true;
    }
    return is_dismissed;
}

/// Closes the popup in front, as Escape does. False when there is none, or it does not let itself be closed.
pub fn dismissTop(self: *Overlay) bool {
    const entry = self.entries.getLastOrNull() orelse return false;
    if (!entry.popup.is_dismissible) return false;
    entry.widget.remove();
    return true;
}

/// Whether a dialog keeps the pointer from the content.
pub fn hasModal(self: *const Overlay) bool {
    for (self.entries.items) |entry| if (entry.popup.is_modal) return true;
    return false;
}

/// Where Tab stays. Null for the content.
pub fn focusScope(self: *const Overlay) ?*Widget {
    const entry = self.entries.getLastOrNull() orelse return null;
    return if (entry.popup.takes_focus) entry.widget else null;
}

/// For `Widget.remove`.
pub fn forget(self: *Overlay, root: *Widget) void {
    const entry = self.entries.orderedRemove(self.find(root) orelse return);
    if (entry.restore) |widget| widget.takeFocus(.program);
    if (entry.popup.closed) |listener| listener.call({});
}

/// For `Ui.letGo`.
pub fn letGo(self: *Overlay, subtree: *Widget) void {
    for (self.entries.items) |*entry| if (subtree.contains(entry.restore)) {
        entry.restore = null;
    };
    // Closing one may close others, so start again each time.
    search: while (true) {
        for (self.entries.items) |entry| if (entry.widget != subtree) if (entry.popup.owner) |owner| if (subtree.contains(owner)) {
            entry.widget.remove();
            continue :search;
        };
        return;
    }
}

/// For `Ui`, when the layout changed.
pub fn arrange(self: *Overlay, surface: Rect) Widget.Error!void {
    // By index: a widget that hears of its focus may open or close others.
    var i: usize = 0;
    while (i < self.entries.items.len) : (i += 1) {
        const widget = self.entries.items[i].widget;
        const size = try widget.measureIn(surface.size());
        try widget.arrangeIn(.fromSize(place(self.entries.items[i].popup, size, surface), size));
        const entry = &self.entries.items[i];
        if (!entry.is_new) continue;
        entry.is_new = false;
        if (!entry.popup.takes_focus) continue;
        entry.restore = widget.ui.focus.widget;
        _ = widget.ui.focus.move(widget, .next);
    }
}

fn place(popup: Popup, size: geometry.Size, surface: Rect) Point {
    const anchor = popup.anchor;
    // Along the axis of the placement: the side that was asked for, unless only the other one has room.
    const vertical = sides(anchor.min.y, anchor.max.y, size.height, surface.min.y, surface.max.y);
    const horizontal = sides(anchor.min.x, anchor.max.x, size.width, surface.min.x, surface.max.x);
    const wanted: Point = switch (popup.placement) {
        .below => .{ .x = anchor.min.x, .y = if (vertical.after or !vertical.before) anchor.max.y else anchor.min.y - size.height },
        .above => .{ .x = anchor.min.x, .y = if (vertical.before or !vertical.after) anchor.min.y - size.height else anchor.max.y },
        .right => .{ .x = if (horizontal.after or !horizontal.before) anchor.max.x else anchor.min.x - size.width, .y = anchor.min.y },
        .left => .{ .x = if (horizontal.before or !horizontal.after) anchor.min.x - size.width else anchor.max.x, .y = anchor.min.y },
        .center => surface.centered(size).min,
    };
    return .{
        .x = @max(surface.min.x, @min(wanted.x, surface.max.x - size.width)),
        .y = @max(surface.min.y, @min(wanted.y, surface.max.y - size.height)),
    };
}

/// Whether `length` fits on each side of an anchor.
fn sides(anchor_min: f32, anchor_max: f32, length: f32, min: f32, max: f32) struct { before: bool, after: bool } {
    return .{ .before = anchor_min - length >= min, .after = anchor_max + length <= max };
}

test "popups flip and stay on the surface" {
    const surface: Rect = .fromSize(.{}, .{ .width = 100, .height = 100 });
    const size: geometry.Size = .{ .width = 40, .height = 30 };
    const low: Rect = .{ .min = .{ .x = 80, .y = 80 }, .max = .{ .x = 95, .y = 90 } };
    try std.testing.expectEqual(Point{ .x = 60, .y = 50 }, place(.{ .anchor = low }, size, surface));
    try std.testing.expectEqual(Point{ .x = 40, .y = 70 }, place(.{ .anchor = low, .placement = .right }, size, surface));
    try std.testing.expectEqual(Point{ .x = 30, .y = 35 }, place(.{ .placement = .center }, size, surface));
}
