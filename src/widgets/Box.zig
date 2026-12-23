//! Children next to each other or below each other. With `part = .panel`, also the surface they lie on.

const Box = @This();

const std = @import("std");
const geometry = @import("../geometry.zig");
const layout = @import("../layout.zig");
const flex = layout.flex;
const Theme = @import("../Theme.zig");
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");
const Rect = geometry.Rect;
const Size = geometry.Size;

widget: Widget,
options: Options,
/// One per child that is not collapsed, in order. `measure` fills it and `arrange` reads it.
items: std.ArrayList(flex.Item) = .empty,

/// What it starts with.
pub const Options = struct {
    axis: geometry.Axis = .vertical,
    /// Between each two children.
    gap: f32 = 0,
    /// Where the children go along the axis when none of them takes the space left over.
    alignment: layout.Alignment = .start,
    part: Theme.Part = .container,
};

pub fn init(self: *Box, ui: *Ui, options: Options) Widget.Error!void {
    self.* = .{ .widget = .init(Box, ui), .options = options };
    self.widget.part = options.part;
    self.widget.role = .group;
}

pub fn deinit(self: *Box) void {
    self.items.deinit(self.widget.ui.allocator);
}

/// To change the options. Asks for a new layout.
pub fn edit(self: *Box) *Options {
    self.widget.relayout();
    return &self.options;
}

pub fn measure(self: *Box, space: Size) Widget.Error!Size {
    const axis = self.options.axis;
    const available = space.along(axis);
    self.items.clearRetainingCapacity();
    var cross: f32 = 0;

    var children = self.laidOut();
    while (children.next()) |child| {
        const length = child.spec.length(axis);
        // Without an end along the axis, so each says what its content needs. Only a percentage has to know the space.
        const size = try child.measureIn(.fromAxes(
            axis,
            if (length == .percent) available else std.math.inf(f32),
            space.across(axis),
        ));
        const margin = child.spec.margin.size().along(axis);
        try self.items.append(self.widget.ui.allocator, .{
            .base = size.along(axis),
            .weight = if (length == .fill) length.fill else 0,
            .min = child.spec.min.along(axis) + margin,
            .max = child.spec.max.along(axis) + margin,
        });
        cross = @max(cross, size.across(axis));
    }

    const items = self.items.items;
    if (!std.math.isInf(available)) {
        flex.distribute(items, available - flex.gaps(items.len, self.options.gap));
        // Content that gets less than it asked for may wrap, and needs more on the other axis.
        children = self.laidOut();
        for (items) |item| {
            const child = children.next().?;
            if (item.weight <= 0 or item.length >= item.base) continue;
            cross = @max(cross, (try child.measureIn(.fromAxes(axis, item.length, space.across(axis)))).across(axis));
        }
    }
    return .fromAxes(axis, flex.total(items, .base, self.options.gap), cross);
}

pub fn arrange(self: *Box, content: Rect) Widget.Error!void {
    const axis = self.options.axis;
    const gap = self.options.gap;
    const items = self.items.items;
    const size = content.size();
    flex.distribute(items, size.along(axis) - flex.gaps(items.len, gap));

    var along = self.options.alignment.offset(size.along(axis), flex.total(items, .length, gap));
    var children = self.laidOut();
    for (items) |item| {
        const offset: Size = .fromAxes(axis, along, 0);
        try children.next().?.arrangeIn(.fromSize(
            content.min.add(.{ .x = offset.width, .y = offset.height }),
            .fromAxes(axis, item.length, size.across(axis)),
        ));
        along += item.length + gap;
    }
}

/// Only where it can be seen. A box that is there for layout lets the pointer through to what is behind it.
pub fn hits(self: *const Box, point: geometry.Point) bool {
    return self.widget.bounds.contains(point) and self.widget.resolvedStyle().surface.normal.a > 0;
}

fn laidOut(self: *const Box) Children {
    return .{ .node = self.widget.first_child };
}

const Children = struct {
    node: ?*Widget,

    fn next(self: *Children) ?*Widget {
        while (self.node) |child| {
            self.node = child.next;
            if (child.visibility != .collapsed) return child;
        }
        return null;
    }
};
