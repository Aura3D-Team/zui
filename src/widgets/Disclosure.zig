//! A title that shows or hides what is below it. With `part = .tree_node` it is a node of a tree: put its children, more
//! of them, into `content`.

const Disclosure = @This();

const draw = @import("../draw.zig");
const geometry = @import("../geometry.zig");
const Box = @import("Box.zig");
const Control = @import("Control.zig");
const Label = @import("Label.zig");
const property = @import("../property.zig");
const Signal = @import("../signal.zig").Signal;
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");
const Rect = geometry.Rect;
const Size = geometry.Size;

widget: Widget,
control: Control = .{},
title: *Label,
content: *Box,
expanded: property.Property(bool),
/// Of a tree node: change it through `setSelected`.
is_selected: bool = false,
/// The title was clicked. It also opened or closed, if there is something to show.
activated: Signal(*Disclosure),

/// What it starts with.
pub const Options = struct {
    title: []const u8 = "",
    is_expanded: bool = false,
    part: enum { header, tree_node } = .header,
};

pub fn init(self: *Disclosure, ui: *Ui, options: Options) Widget.Error!void {
    self.* = .{
        .widget = .init(Disclosure, ui),
        .title = undefined,
        .content = undefined,
        .expanded = .init(ui.allocator, options.is_expanded),
        .activated = .init(ui.allocator),
    };
    self.widget.part = if (options.part == .header) .header else .tree_node;
    self.widget.role = .group;
    Control.prepare(&self.widget);
    self.title = try self.widget.add(Label, .{ .text = options.title });
    self.widget.name = self.title.text;
    self.content = try self.widget.add(Box, .{});
    self.show(options.is_expanded);
    _ = try self.expanded.changed.connect(self, show);
}

pub fn deinit(self: *Disclosure) void {
    self.expanded.deinit();
    self.activated.deinit();
}

/// Only shows it: the app decides what a selection means.
pub fn setSelected(self: *Disclosure, is_selected: bool) void {
    self.is_selected = is_selected;
    self.widget.ui.needs_paint = true;
}

pub fn measure(self: *Disclosure, space: Size) Widget.Error!Size {
    const title = try self.title.widget.measureIn(space);
    const body = try self.content.widget.measureIn(space.sub(.{ .width = self.indent() }));
    return .{
        .width = @max(self.gutter() + title.width, self.indent() + body.width),
        .height = self.titleHeight() + body.height,
    };
}

pub fn arrange(self: *Disclosure, area: Rect) Widget.Error!void {
    const height = self.titleHeight();
    try self.title.widget.arrangeIn(.{
        .min = area.min.add(.{ .x = self.gutter() }),
        .max = .{ .x = area.max.x, .y = area.min.y + height },
    });
    try self.content.widget.arrangeIn(.{ .min = area.min.add(.{ .x = self.indent(), .y = height }), .max = area.max });
}

/// Only the title is the control.
pub fn hits(self: *const Disclosure, point: geometry.Point) bool {
    return self.titleRect().contains(point);
}

pub fn event(self: *Disclosure, what: Widget.Event) bool {
    // What the children had no use for is not meant for the title.
    if (what == .key_down and !self.widget.hasFocus()) return false;
    if (what == .pointer_down and !self.titleRect().contains(what.pointer_down.position)) return false;
    switch (self.control.event(&self.widget, what)) {
        .ignored => return false,
        .handled => {},
        .activated => {
            if (self.canFold()) self.expanded.set(!self.expanded.value);
            self.activated.emit(self);
        },
    }
    return true;
}

pub fn tick(self: *Disclosure, delta_seconds: f32) bool {
    return self.control.tick(&self.widget, delta_seconds);
}

pub fn paint(self: *Disclosure, list: *draw.List) Widget.Error!void {
    const area = self.titleRect();
    try self.control.paint(&self.widget, area, self.is_selected, list);
    if (!self.canFold()) return;
    const style = self.widget.resolvedStyle();
    const side = self.arrowSide();
    try list.arrow(
        .fromSize(.{ .x = area.min.x + style.padding / 2, .y = area.center().y - side / 2 }, .{ .width = side, .height = side }),
        if (self.expanded.value) .down else .right,
        style.text.fade(self.widget.opacity()),
    );
}

fn show(self: *Disclosure, is_expanded: bool) void {
    self.content.widget.setVisibility(if (is_expanded) .visible else .collapsed);
}

/// A leaf of a tree has nothing to show.
fn canFold(self: *const Disclosure) bool {
    return self.widget.part == .header or self.content.widget.first_child != null;
}

fn titleHeight(self: *const Disclosure) f32 {
    return @max(Control.rowHeight(&self.widget), self.title.widget.measured.height);
}

fn titleRect(self: *const Disclosure) Rect {
    var area = self.widget.bounds;
    area.max.y = @min(area.max.y, area.min.y + self.titleHeight());
    return area;
}

fn arrowSide(self: *const Disclosure) f32 {
    return Control.rowHeight(&self.widget) * self.widget.ui.theme.metrics.arrow;
}

/// Left of the title, for the arrow.
fn gutter(self: *const Disclosure) f32 {
    return self.arrowSide() + self.widget.resolvedStyle().padding;
}

/// Left of the content.
fn indent(self: *const Disclosure) f32 {
    return if (self.widget.part == .tree_node) self.widget.ui.theme.metrics.indent else 0;
}
