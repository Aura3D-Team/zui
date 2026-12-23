//! A box to tick, and the text next to it. With `part = .radio` it is one of several choices: a click only turns it on,
//! and `RadioGroup` turns the others off.

const CheckBox = @This();

const draw = @import("../draw.zig");
const geometry = @import("../geometry.zig");
const Control = @import("Control.zig");
const Label = @import("Label.zig");
const Property = @import("../property.zig").Property;
const Transition = @import("../animation.zig").Transition;
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");
const Rect = geometry.Rect;
const Size = geometry.Size;

widget: Widget,
control: Control = .{},
label: *Label,
checked: Property(bool),
/// How much of the mark shows.
mark: Transition,

/// What it starts with.
pub const Options = struct {
    text: []const u8 = "",
    checked: bool = false,
    part: enum { checkbox, radio } = .checkbox,
};

pub fn init(self: *CheckBox, ui: *Ui, options: Options) Widget.Error!void {
    const shown: f32 = if (options.checked) 1 else 0;
    self.* = .{
        .widget = .init(CheckBox, ui),
        .label = undefined,
        .checked = .init(ui.allocator, options.checked),
        .mark = .{ .value = shown, .target = shown },
    };
    self.widget.part = if (options.part == .radio) .radio else .checkbox;
    self.widget.role = if (options.part == .radio) .radio else .checkbox;
    Control.prepare(&self.widget);
    self.label = try self.widget.add(Label, .{ .text = options.text });
    self.widget.name = self.label.text;
    _ = try self.checked.changed.connect(self, slideMark);
}

pub fn deinit(self: *CheckBox) void {
    self.checked.deinit();
}

pub fn measure(self: *CheckBox, space: Size) Widget.Error!Size {
    const side = self.markSide() + self.widget.resolvedStyle().padding;
    const label = try self.label.widget.measureIn(space.sub(.{ .width = side }));
    return .{ .width = side + label.width, .height = @max(label.height, Control.rowHeight(&self.widget)) };
}

pub fn arrange(self: *CheckBox, content: Rect) Widget.Error!void {
    var rest = content;
    rest.min.x += self.markSide() + self.widget.resolvedStyle().padding;
    try self.label.widget.arrangeIn(rest);
}

pub fn event(self: *CheckBox, what: Widget.Event) bool {
    switch (self.control.event(&self.widget, what)) {
        .ignored => return false,
        .handled => {},
        .activated => self.checked.set(self.widget.part == .radio or !self.checked.value),
    }
    return true;
}

pub fn tick(self: *CheckBox, delta_seconds: f32) bool {
    const is_moving = self.mark.tick(delta_seconds);
    return self.control.tick(&self.widget, delta_seconds) or is_moving;
}

pub fn paint(self: *CheckBox, list: *draw.List) Widget.Error!void {
    const content = self.widget.contentRect();
    const side = self.markSide();
    const box: Rect = .fromSize(.{ .x = content.min.x, .y = content.center().y - side / 2 }, .{ .width = side, .height = side });
    try self.control.paint(&self.widget, box, false, list);
    const style = self.widget.resolvedStyle();
    const shown = self.mark.value * side * 0.45;
    try list.rect(box.centered(.{ .width = shown, .height = shown }), .{
        .fill = style.accent.fade(self.widget.opacity() * self.mark.value),
        .radii = .all(if (self.widget.part == .radio) style.radius else 1),
    });
}

fn markSide(self: *const CheckBox) f32 {
    return Control.rowHeight(&self.widget) * self.widget.resolvedStyle().mark;
}

fn slideMark(self: *CheckBox, checked: bool) void {
    self.mark.start(if (checked) 1 else 0, self.widget.ui.theme.metrics.hover_seconds);
    self.widget.animate();
    self.widget.ui.needs_paint = true;
}
