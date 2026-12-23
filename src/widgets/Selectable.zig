//! A row that can be chosen: the building block of lists, menus, dropdowns and tabs. It does not know its neighbors;
//! whoever owns it says which one is selected.

const Selectable = @This();

const draw = @import("../draw.zig");
const geometry = @import("../geometry.zig");
const Control = @import("Control.zig");
const Label = @import("Label.zig");
const Signal = @import("../signal.zig").Signal;
const Theme = @import("../Theme.zig");
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");

widget: Widget,
control: Control = .{},
label: *Label,
/// Dimmed, on the right.
detail: ?*Label = null,
is_selected: bool = false,
/// Carries the row, so that one listener can serve a whole list.
activated: Signal(*Selectable),

/// What it starts with. `detail` stands at the right, as the shortcut of a menu item.
pub const Options = struct {
    text: []const u8 = "",
    detail: []const u8 = "",
    part: Theme.Part = .selectable,
};

pub fn init(self: *Selectable, ui: *Ui, options: Options) Widget.Error!void {
    self.* = .{ .widget = .init(Selectable, ui), .label = undefined, .activated = .init(ui.allocator) };
    self.widget.part = options.part;
    self.widget.role = .list_item;
    Control.prepare(&self.widget);
    self.label = try self.widget.add(Label, .{ .text = options.text });
    self.widget.name = self.label.text;
    if (options.detail.len == 0) return;
    const detail = try self.widget.add(Label, .{ .text = options.detail, .alignment = .right });
    detail.widget.style().text = ui.theme.parts.get(.label).text.fade(0.55);
    self.detail = detail;
}

pub fn deinit(self: *Selectable) void {
    self.activated.deinit();
}

/// Only shows it: the app decides what a selection means.
pub fn setSelected(self: *Selectable, is_selected: bool) void {
    if (self.is_selected == is_selected) return;
    self.is_selected = is_selected;
    self.widget.ui.needs_paint = true;
}

pub fn insets(self: *const Selectable) geometry.Thickness {
    return Control.insets(&self.widget);
}

pub fn measure(self: *Selectable, space: geometry.Size) Widget.Error!geometry.Size {
    var size = try self.label.widget.measureIn(space);
    if (self.detail) |detail| {
        const extra = try detail.widget.measureIn(space);
        const gap = 3 * self.widget.resolvedStyle().padding;
        size = .{ .width = size.width + gap + extra.width, .height = @max(size.height, extra.height) };
    }
    return size.max(.{ .height = Control.rowHeight(&self.widget) });
}

pub fn event(self: *Selectable, what: Widget.Event) bool {
    switch (self.control.event(&self.widget, what)) {
        .ignored => return false,
        .handled => {},
        .activated => self.activated.emit(self),
    }
    return true;
}

pub fn tick(self: *Selectable, delta_seconds: f32) bool {
    return self.control.tick(&self.widget, delta_seconds);
}

pub fn paint(self: *Selectable, list: *draw.List) Widget.Error!void {
    try self.control.paint(&self.widget, self.widget.bounds, self.is_selected, list);
}
