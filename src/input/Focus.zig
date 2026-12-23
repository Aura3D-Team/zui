//! Which widget has the keyboard, and where Tab goes next.

const Focus = @This();

// lint: allow(import_cycle) it points to a widget, whose events name its `Reason`
const Widget = @import("../Widget.zig");

widget: ?*Widget = null,

/// How the focus came. Only the keyboard shows a ring.
pub const Reason = enum { pointer, keyboard, program };

/// `Widget.takeFocus` checks first whether the widget may have it.
pub fn set(self: *Focus, widget: ?*Widget, reason: Reason) void {
    const last = self.widget;
    if (last == widget) return;
    self.widget = widget;
    if (last) |old| {
        old.ui.needs_paint = true;
        _ = old.send(.focus_out);
    }
    const new = widget orelse return;
    new.ui.needs_paint = true;
    if (self.widget == new) _ = new.send(.{ .focus_in = reason });
}

/// To the next widget in tree order that can have it, or the one before. After the last comes the first. False when
/// there is none.
pub fn move(self: *Focus, root: *Widget, direction: enum { next, previous }) bool {
    // From the start when the focus is outside, as when a menu opens.
    const start = if (root.contains(self.widget)) self.widget orelse root else root;
    var node = start;
    while (true) {
        node = switch (direction) {
            .next => after(root, node),
            .previous => before(root, node),
        };
        if (node.is_focusable and node.isShown() and node.isActive()) {
            node.takeFocus(.keyboard);
            return true;
        }
        if (node == start) return false;
    }
}

/// Children come after their parent.
fn after(root: *Widget, widget: *Widget) *Widget {
    if (widget.first_child) |child| return child;
    var node = widget;
    while (node != root) : (node = node.parent.?) if (node.next) |next| return next;
    return root;
}

fn before(root: *Widget, widget: *Widget) *Widget {
    var node = if (widget == root) root else widget.previous orelse return widget.parent.?;
    while (node.last_child) |child| node = child;
    return node;
}
