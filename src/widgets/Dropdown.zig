//! Shows one choice, and opens a list to pick another. It keeps the keyboard while the list is open: Up and Down move,
//! Enter takes.

const Dropdown = @This();

const draw = @import("../draw.zig");
const geometry = @import("../geometry.zig");
const Control = @import("Control.zig");
const Label = @import("Label.zig");
const Menu = @import("Menu.zig");
const Paragraph = @import("../text.zig").Paragraph;
const Property = @import("../property.zig").Property;
const Selectable = @import("Selectable.zig");
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");
const Size = geometry.Size;

widget: Widget,
control: Control = .{},
label: *Label,
/// Change them through `setItems`.
options: Options,
selected: Property(?usize),
/// While it is open.
list: ?*Menu = null,
highlighted: usize = 0,

/// What it starts with.
pub const Options = struct {
    /// Not copied.
    items: []const []const u8 = &.{},
    selected: ?usize = null,
    /// Shown while nothing is selected. Not copied.
    placeholder: []const u8 = "",
};

pub fn init(self: *Dropdown, ui: *Ui, options: Options) Widget.Error!void {
    self.* = .{
        .widget = .init(Dropdown, ui),
        .label = undefined,
        .options = options,
        .selected = .init(ui.allocator, options.selected),
    };
    self.widget.part = .dropdown;
    self.widget.role = .dropdown;
    Control.prepare(&self.widget);
    self.label = try self.widget.add(Label, .{});
    self.show(options.selected);
    _ = try self.selected.changed.connect(self, show);
}

pub fn deinit(self: *Dropdown) void {
    self.selected.deinit();
}

/// Not copied. Selects nothing.
pub fn setItems(self: *Dropdown, items: []const []const u8) void {
    self.close();
    self.options.items = items;
    self.selected.set(null);
    self.widget.relayout();
}

pub fn insets(self: *const Dropdown) geometry.Thickness {
    var around = Control.insets(&self.widget);
    around.right += Control.rowHeight(&self.widget) * self.widget.ui.theme.metrics.arrow + around.left;
    return around;
}

/// As wide as the longest item, so it does not change with the choice.
pub fn measure(self: *Dropdown, space: Size) Widget.Error!Size {
    const ui = self.widget.ui;
    var size = try self.label.widget.measureIn(space);
    for (self.options.items) |item| {
        var paragraph: Paragraph = try .init(ui.allocator, item, .{
            .font = ui.font,
            .size = ui.theme.metrics.font_size,
            .scale = ui.scale,
        });
        defer paragraph.deinit();
        size = size.max(paragraph.size);
    }
    return size.max(.{ .height = Control.rowHeight(&self.widget) });
}

pub fn event(self: *Dropdown, what: Widget.Event) bool {
    if (what == .key_down and self.options.items.len > 0) {
        const last = self.options.items.len - 1;
        const at = if (self.list != null) self.highlighted else self.selected.value orelse 0;
        const wanted = switch (what.key_down.key) {
            .up => at -| 1,
            .down => @min(at + 1, last),
            .enter, .space => {
                if (self.list == null) return self.open();
                self.close();
                self.selected.set(self.highlighted);
                return true;
            },
            // The focus moves on, and the list does not stay behind.
            .tab => {
                self.close();
                return false;
            },
            else => return false,
        };
        if (self.list == null) self.selected.set(wanted) else self.highlight(wanted);
        return true;
    }
    switch (self.control.event(&self.widget, what)) {
        .ignored => return false,
        .handled => {},
        .activated => if (self.list == null) return self.open() else self.close(),
    }
    return true;
}

pub fn tick(self: *Dropdown, delta_seconds: f32) bool {
    return self.control.tick(&self.widget, delta_seconds);
}

pub fn paint(self: *Dropdown, list: *draw.List) Widget.Error!void {
    try self.control.paint(&self.widget, self.widget.bounds, self.list != null, list);
    const side = Control.rowHeight(&self.widget) * self.widget.ui.theme.metrics.arrow;
    const style = self.widget.resolvedStyle();
    const bounds = self.widget.bounds;
    try list.arrow(.fromSize(.{ .x = bounds.max.x - style.padding - side, .y = bounds.center().y - side / 2 }, .{
        .width = side,
        .height = side,
    }), .down, style.text.fade(self.widget.opacity()));
}

fn open(self: *Dropdown) bool {
    self.fill() catch self.close();
    return true;
}

fn fill(self: *Dropdown) Widget.Error!void {
    const ui = self.widget.ui;
    if (self.options.items.len == 0) return;
    const list = try ui.overlay.open(ui, Menu, .{}, .{
        .anchor = self.widget.bounds,
        .owner = &self.widget,
        .takes_focus = false,
        .closed = .init(self, forgetList),
    });
    self.list = list;
    list.widget.layout().min.width = self.widget.bounds.size().width;
    for (self.options.items) |text| _ = try (try list.addItem(text, "")).activated.connect(self, take);
    self.highlight(self.selected.value orelse 0);
}

/// Closes the list, if it is open, without a choice.
pub fn close(self: *Dropdown) void {
    if (self.list) |list| list.widget.remove();
}

fn forgetList(self: *Dropdown) void {
    self.list = null;
    self.widget.ui.needs_paint = true;
}

fn take(self: *Dropdown, item: *Selectable) void {
    // The press moved it to the item.
    self.widget.takeFocus(.pointer);
    self.selected.set(item.widget.siblingIndex());
}

fn highlight(self: *Dropdown, index: usize) void {
    self.highlighted = index;
    self.list.?.reveal(index);
    var i: usize = 0;
    var node = self.list.?.column.widget.first_child;
    while (node) |row| : ({
        node = row.next;
        i += 1;
    }) row.as(Selectable).setSelected(i == index);
}

fn show(self: *Dropdown, selected: ?usize) void {
    const text = if (selected) |index| self.options.items[index] else self.options.placeholder;
    // Without memory the old text stays, which the next change puts right.
    self.label.setText(text) catch {};
    self.label.options.strength = if (selected == null) 0.5 else 1;
    self.widget.ui.needs_paint = true;
}
