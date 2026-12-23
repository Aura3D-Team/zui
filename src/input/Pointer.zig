//! Which widget is under the pointer, which one holds on to it, and how many clicks a press is.

const Pointer = @This();

const std = @import("std");
const event = @import("../event.zig");
const Widget = @import("../Widget.zig");
const Point = @import("../geometry.zig").Point;
// lint: allow(import_cycle) one part of `Ui`, that looks for the widget below
const Ui = @import("../Ui.zig");

/// The deepest widget under the pointer. Its parents count as hovered too.
hovered: ?*Widget = null,
/// Gets every move and the release, wherever the pointer goes: a press that began here, or a drag.
captured: ?*Widget = null,
/// Null while no pointer is over the surface.
position: ?Point = null,
/// The finger that moves the interface. Until it lifts, the mouse is ignored: systems invent one that follows it.
finger: ?u64 = null,
press: Press = .{},

const Press = struct {
    target: ?*Widget = null,
    button: event.Pointer.Button = .left,
    position: Point = .{},
    time_ns: u64 = 0,
    click_count: u32 = 0,
    /// A scroll view took it over.
    is_drag: bool = false,
};

/// The second press of a double click comes within this time and this many logical pixels.
const double_click_ns = 400 * std.time.ns_per_ms;
const double_click_distance = 5;

/// Like `down` and `up`, returns whether the interface used the event. Over a widget that is always the case, so that a
/// click on a panel does not go through to the world behind it.
pub fn move(self: *Pointer, ui: *const Ui, at: event.Pointer) bool {
    if (!self.listensTo(at)) return false;
    self.position = at.position;
    // A scroll view takes a finger that began on a button inside it.
    if (at.kind == .touch and !self.press.is_drag) if (self.press.target) |target| {
        var node = target.parent;
        while (node) |widget| : (node = widget.parent) {
            if (!widget.send(.{ .pointer_drag = .{ .at = at, .pressed_at = self.press.position } })) continue;
            self.press.is_drag = true;
            return true;
        }
    };
    const target = self.captured orelse target: {
        self.hover(ui.widgetAt(at.position));
        break :target self.hovered orelse return false;
    };
    _ = if (target == self.captured) target.send(.{ .pointer_move = at }) else target.bubble(.{ .pointer_move = at });
    return true;
}

/// Presses what is under the pointer.
pub fn down(self: *Pointer, ui: *const Ui, at: event.Pointer) bool {
    if (at.kind == .touch and self.finger == null) self.finger = at.id;
    if (!self.listensTo(at)) return false;
    self.position = at.position;
    // A finger arrives without moving there first.
    if (self.captured == null) self.hover(ui.widgetAt(at.position));

    const last = self.press;
    const is_repeated = last.click_count > 0 and last.target == self.hovered and last.button == at.button and
        at.time_ns -| last.time_ns <= double_click_ns and last.position.distance(at.position) <= double_click_distance;
    self.press = .{
        .target = self.hovered,
        .button = at.button,
        .position = at.position,
        .time_ns = at.time_ns,
        .click_count = if (is_repeated) last.click_count + 1 else 1,
    };

    const target = self.captured orelse self.hovered orelse return false;
    var counted = at;
    counted.click_count = self.press.click_count;
    _ = target.bubble(.{ .pointer_down = counted });
    return true;
}

/// Ends the press. Whether it was a click is for the widget to say.
pub fn up(self: *Pointer, ui: *const Ui, at: event.Pointer) bool {
    if (!self.listensTo(at)) return false;
    self.position = at.position;
    if (self.captured == null) self.hover(ui.widgetAt(at.position));
    const target = self.captured orelse self.hovered;
    if (target) |widget| _ = widget.bubble(.{ .pointer_up = at });
    if (at.kind == .touch) {
        self.finger = null;
        self.leave();
    }
    return target != null;
}

/// Ends the press without a click.
pub fn cancel(self: *Pointer) void {
    self.finger = null;
    self.capture(null);
    self.press = .{};
    self.leave();
}

/// The pointer is gone from the surface. A capture stays: dragging out of the window is normal.
pub fn leave(self: *Pointer) void {
    self.position = null;
    if (self.captured == null) self.hover(null);
}

/// Whoever had the pointer is told that its press is over. Widgets ask for it with `Widget.capturePointer`.
pub fn capture(self: *Pointer, widget: ?*Widget) void {
    const old = self.captured;
    if (old == widget) return;
    self.captured = widget;
    if (old) |loser| _ = loser.send(.pointer_cancel);
}

/// The end of a capture as it should be, from the widget that had it.
pub fn release(self: *Pointer, widget: *Widget) void {
    if (self.captured != widget) return;
    self.captured = null;
    // The pointer may be over something else by now.
    widget.ui.needs_hover = true;
}

/// Looks again, after the widgets moved under a pointer that did not.
pub fn refresh(self: *Pointer, ui: *const Ui) void {
    if (self.captured != null) return;
    self.hover(if (self.position) |position| ui.widgetAt(position) else null);
}

/// Points at nothing in `subtree` anymore.
pub fn letGo(self: *Pointer, subtree: *Widget) void {
    if (subtree.contains(self.captured)) self.capture(null);
    if (subtree.contains(self.press.target)) self.press = .{};
    if (subtree.contains(self.hovered)) self.hover(subtree.parent);
}

fn listensTo(self: *const Pointer, at: event.Pointer) bool {
    return if (self.finger) |finger| at.kind == .touch and at.id == finger else at.kind != .touch;
}

/// Tells the widgets that the pointer left, then those that it entered. Parents of both hear nothing.
fn hover(self: *Pointer, new: ?*Widget) void {
    const old = self.hovered;
    if (old == new) return;
    self.hovered = new;
    (old orelse new.?).ui.needs_paint = true;

    var shared = old;
    while (shared) |widget| : (shared = widget.parent) if (widget.contains(new)) break;
    tell(old, shared, .pointer_leave);
    // A widget that was told may have changed the tree, and with it this.
    if (self.hovered == new) tell(new, shared, .pointer_enter);
}

/// From `first` up to `end`, without `end`. Nothing disabled lights up.
fn tell(first: ?*Widget, end: ?*Widget, what: Widget.Event) void {
    var node = first;
    while (node != end) {
        const widget = node orelse return;
        node = widget.parent;
        if (what == .pointer_leave or widget.isActive()) _ = widget.send(what);
    }
}
