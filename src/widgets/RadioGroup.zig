//! One choice out of several that are all visible. Up and Down move it.

const RadioGroup = @This();

const Box = @import("Box.zig");
const CheckBox = @import("CheckBox.zig");
const Property = @import("../property.zig").Property;
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");

widget: Widget,
/// Holds the buttons.
column: *Box,
selected: Property(?usize),

/// What it starts with.
pub const Options = struct {
    items: []const []const u8 = &.{},
    selected: ?usize = null,
};

pub fn init(self: *RadioGroup, ui: *Ui, options: Options) Widget.Error!void {
    self.* = .{ .widget = .init(RadioGroup, ui), .column = undefined, .selected = .init(ui.allocator, options.selected) };
    self.widget.role = .group;
    self.column = try self.widget.add(Box, .{});
    for (options.items, 0..) |text, i| {
        const button = try self.column.widget.add(CheckBox, .{ .text = text, .part = .radio, .checked = options.selected == i });
        _ = try button.checked.changed.connect(self, take);
    }
    _ = try self.selected.changed.connect(self, show);
}

pub fn deinit(self: *RadioGroup) void {
    self.selected.deinit();
}

pub fn event(self: *RadioGroup, what: Widget.Event) bool {
    const pressed = switch (what) {
        .key_down => |pressed| pressed.key,
        else => return false,
    };
    const count = self.column.widget.childCount();
    const at = self.selected.value orelse return false;
    switch (pressed) {
        .up => self.selected.set(at -| 1),
        .down => self.selected.set(@min(at + 1, count - 1)),
        else => return false,
    }
    return true;
}

/// A button was turned on. It is the one that is not selected yet.
fn take(self: *RadioGroup, checked: bool) void {
    if (!checked) return;
    var i: usize = 0;
    var node = self.column.widget.first_child;
    while (node) |child| : ({
        node = child.next;
        i += 1;
    }) if (child.as(CheckBox).checked.value and self.selected.value != i) return self.selected.set(i);
}

fn show(self: *RadioGroup, selected: ?usize) void {
    var i: usize = 0;
    var node = self.column.widget.first_child;
    while (node) |child| : ({
        node = child.next;
        i += 1;
    }) child.as(CheckBox).checked.set(selected == i);
}
