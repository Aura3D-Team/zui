//! Shows a part of something larger: its one child, moved by the wheel, the bars or a finger.
//!
//! ```zig
//! const scroll = try panel.widget.add(zui.widgets.ScrollView, .{});
//! const rows = try scroll.widget.add(zui.widgets.Box, .{});
//! ```

const ScrollView = @This();

const std = @import("std");
const draw = @import("../draw.zig");
const event_types = @import("../event.zig");
const geometry = @import("../geometry.zig");
const Transition = @import("../animation.zig").Transition;
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");
const Axis = geometry.Axis;
const Point = geometry.Point;
const Rect = geometry.Rect;
const Size = geometry.Size;

widget: Widget,
options: Options,
/// How far the content moved, per axis: indexed by `Axis`.
offset: [2]Transition = .{ .{}, .{} },
content: Size = .{},
drag: Drag = .none,

const Drag = union(enum) {
    none,
    /// A bar, held this far from the start of its thumb.
    thumb: struct { axis: Axis, grip: f32 },
    finger: Finger,
    /// Let go while moving, in logical pixels per second.
    fling: Point,
};
const Finger = struct { last: Point, time_ns: u64, velocity: Point = .{} };

/// Which axes scroll. On the others, the content gets the size of the view.
pub const Options = struct {
    horizontal: bool = false,
    vertical: bool = true,
};

/// A finger moves this far before it scrolls instead of pressing what is under it.
const slop = 8;
const fling_min_speed = 120;
/// A finger that rested this long before it lifts lets nothing fly.
const fling_rest_ns = 50 * std.time.ns_per_ms;
/// What is left of a fling's speed after a second.
const fling_kept = 0.04;

pub fn init(self: *ScrollView, ui: *Ui, options: Options) Widget.Error!void {
    self.* = .{ .widget = .init(ScrollView, ui), .options = options };
    self.widget.part = .scroll_view;
    self.widget.role = .scroll_view;
    self.widget.clips_children = true;
}

/// Shows `area`, a place in the surface such as the bounds of a child, by scrolling as little as possible.
pub fn scrollTo(self: *ScrollView, area: Rect) void {
    const view = self.widget.contentRect();
    for ([_]Axis{ .horizontal, .vertical }) |axis| {
        const before = along(area.min, axis) - along(view.min, axis);
        const after = along(area.max, axis) - along(view.max, axis);
        const change = if (before < 0) before else if (after > 0) @min(after, before) else continue;
        // From where the content is, as `area` is too, and not from where it slides to.
        self.moveTo(axis, self.offset[@backingInt(axis)].value + change, true);
    }
}

/// The bars always have their room. If they came and went, the content would wrap anew each time, and could change
/// whether it needs them.
pub fn insets(self: *const ScrollView) geometry.Thickness {
    var around = self.widget.spec.padding;
    const bar = self.widget.ui.theme.metrics.scrollbar_width;
    if (self.options.vertical) around.right += bar;
    if (self.options.horizontal) around.bottom += bar;
    return around;
}

/// Wants no room along the axes that scroll: give it a size, or let it fill.
pub fn measure(self: *ScrollView, space: Size) Widget.Error!Size {
    self.content = try self.widget.measureChildren(.{
        .width = if (self.options.horizontal) std.math.inf(f32) else space.width,
        .height = if (self.options.vertical) std.math.inf(f32) else space.height,
    });
    return .{
        .width = if (self.options.horizontal) 0 else self.content.width,
        .height = if (self.options.vertical) 0 else self.content.height,
    };
}

pub fn arrange(self: *ScrollView, view: Rect) Widget.Error!void {
    for ([_]Axis{ .horizontal, .vertical }) |axis| {
        const offset = &self.offset[@backingInt(axis)];
        const limit = self.limitOf(axis, view.size());
        if (offset.value > limit or offset.target > limit) offset.* = .{ .value = limit, .target = limit };
    }
    const child = self.widget.first_child orelse return;
    const moved: Point = .{ .x = self.offset[0].value, .y = self.offset[1].value };
    try child.arrangeIn(.fromSize(view.min.sub(moved), self.content.max(view.size())));
}

pub fn event(self: *ScrollView, what: Widget.Event) bool {
    switch (what) {
        .wheel => |wheel| {
            const line = 3 * self.widget.ui.theme.metrics.row_height;
            const is_sideways = wheel.modifiers.shift or !self.options.vertical;
            const delta: Point = if (is_sideways) .{ .x = wheel.delta.x + wheel.delta.y } else wheel.delta;
            self.drag = .none;
            const x = self.moveBy(.horizontal, delta.x * line, true);
            // At its end, an outer view goes on.
            return self.moveBy(.vertical, delta.y * line, true) or x;
        },
        .pointer_down => |at| {
            if (at.button != .left) return false;
            for ([_]Axis{ .horizontal, .vertical }) |axis| {
                const bar = self.barOf(axis) orelse continue;
                if (!bar.track.contains(at.position)) continue;
                const place = along(at.position, axis);
                const start = along(bar.thumb.min, axis);
                const length = bar.thumb.size().along(axis);
                const grip = if (bar.thumb.contains(at.position)) place - start else length / 2;
                self.drag = .{ .thumb = .{ .axis = axis, .grip = grip } };
                self.widget.capturePointer();
                self.dragThumb(at.position);
                return true;
            }
            if (at.kind != .touch) return false;
            // Catches a fling, or begins to scroll where there is nothing to press.
            self.drag = .{ .finger = .{ .last = at.position, .time_ns = at.time_ns } };
            self.widget.capturePointer();
            return true;
        },
        .pointer_drag => |drag| {
            const moved = drag.at.position.sub(drag.pressed_at);
            const axis: Axis = if (@abs(moved.x) > @abs(moved.y)) .horizontal else .vertical;
            if (@abs(along(moved, axis)) < slop or !self.canMove(axis, -along(moved, axis))) return false;
            self.drag = .{ .finger = .{ .last = drag.at.position, .time_ns = drag.at.time_ns } };
            self.widget.capturePointer();
            return true;
        },
        .pointer_move => |at| switch (self.drag) {
            .thumb => self.dragThumb(at.position),
            .finger => |*finger| self.dragFinger(finger, at),
            else => return false,
        },
        .pointer_up => |at| {
            const velocity = switch (self.drag) {
                .finger => |finger| if (at.time_ns -| finger.time_ns < fling_rest_ns) finger.velocity else Point{},
                .thumb => Point{},
                else => return false,
            };
            self.drag = if (velocity.distance(.{}) >= fling_min_speed) .{ .fling = velocity } else .none;
            self.widget.ui.pointer.release(&self.widget);
            self.widget.ui.needs_paint = true;
            if (self.drag == .fling) self.widget.animate();
        },
        .pointer_cancel => {
            self.drag = .none;
            self.widget.ui.needs_paint = true;
        },
        else => return false,
    }
    return true;
}

pub fn tick(self: *ScrollView, delta_seconds: f32) bool {
    if (self.drag == .fling) {
        const velocity = &self.drag.fling;
        const x = self.moveBy(.horizontal, velocity.x * delta_seconds, false);
        const y = self.moveBy(.vertical, velocity.y * delta_seconds, false);
        velocity.* = velocity.scale(std.math.pow(f32, fling_kept, delta_seconds));
        if (!(x or y) or velocity.distance(.{}) < fling_min_speed / 6) self.drag = .none;
    }
    const x = self.offset[0].tick(delta_seconds);
    const y = self.offset[1].tick(delta_seconds);
    self.widget.relayout();
    return x or y or self.drag == .fling;
}

/// The bars lie over the content's frame, outside of where children are clipped.
pub fn paint(self: *ScrollView, list: *draw.List) Widget.Error!void {
    const theme = &self.widget.ui.theme;
    try list.rect(self.widget.bounds, .{ .fill = self.widget.resolvedStyle().surface.normal });
    for ([_]Axis{ .horizontal, .vertical }) |axis| {
        const bar = self.barOf(axis) orelse continue;
        const thumb = theme.parts.get(.scroll_thumb);
        const is_held = self.drag == .thumb and self.drag.thumb.axis == axis;
        try list.rect(bar.track, .{ .fill = theme.parts.get(.scroll_track).surface.normal });
        try list.rect(bar.thumb, .{
            .fill = if (is_held) thumb.surface.active else thumb.surface.normal,
            .radii = .all(thumb.radius),
        });
    }
}

const Bar = struct { track: Rect, thumb: Rect };

/// Null when everything fits.
fn barOf(self: *const ScrollView, axis: Axis) ?Bar {
    const view = self.widget.contentRect();
    const limit = self.limitOf(axis, view.size());
    if (limit <= 0) return null;
    const width = self.widget.ui.theme.metrics.scrollbar_width;
    var track = view;
    switch (axis) {
        .horizontal => {
            track.min.y = view.max.y;
            track.max.y = view.max.y + width;
        },
        .vertical => {
            track.min.x = view.max.x;
            track.max.x = view.max.x + width;
        },
    }
    const length = track.size().along(axis);
    const thumb_length = @min(length, @max(2 * width, length * length / self.content.along(axis)));
    const start = (length - thumb_length) * self.offset[@backingInt(axis)].value / limit;
    const shift: Size = .fromAxes(axis, start, 0);
    const thumb: Rect = .fromSize(track.min.add(.{ .x = shift.width, .y = shift.height }), .fromAxes(axis, thumb_length, width));
    return .{ .track = track, .thumb = thumb };
}

fn dragThumb(self: *ScrollView, position: Point) void {
    const thumb = self.drag.thumb;
    const bar = self.barOf(thumb.axis) orelse return;
    const travel = bar.track.size().along(thumb.axis) - bar.thumb.size().along(thumb.axis);
    if (travel <= 0) return;
    const start = along(position, thumb.axis) - thumb.grip - along(bar.track.min, thumb.axis);
    self.moveTo(thumb.axis, start / travel * self.limitOf(thumb.axis, self.widget.contentRect().size()), false);
}

fn dragFinger(self: *ScrollView, finger: *Finger, at: event_types.Pointer) void {
    const moved = finger.last.sub(at.position);
    _ = self.moveBy(.horizontal, moved.x, false);
    _ = self.moveBy(.vertical, moved.y, false);
    const seconds = @as(f32, @floatFromInt(at.time_ns -| finger.time_ns)) / std.time.ns_per_s;
    finger.last = at.position;
    finger.time_ns = at.time_ns;
    if (seconds <= 0) return;
    // The newest move counts most. After a rest it is slow, and nothing flies.
    const speed = moved.scale(1 / seconds);
    const share = @min(1, seconds / 0.03);
    finger.velocity = finger.velocity.scale(1 - share).add(speed.scale(share));
}

/// False when it was at that end already.
fn moveBy(self: *ScrollView, axis: Axis, delta: f32, is_smooth: bool) bool {
    if (!self.canMove(axis, delta)) return false;
    self.moveTo(axis, self.offset[@backingInt(axis)].target + delta, is_smooth);
    return true;
}

fn canMove(self: *const ScrollView, axis: Axis, delta: f32) bool {
    const target = self.offset[@backingInt(axis)].target;
    return delta < 0 and target > 0 or delta > 0 and target < self.limitOf(axis, self.widget.contentRect().size());
}

fn moveTo(self: *ScrollView, axis: Axis, wanted: f32, is_smooth: bool) void {
    const target = std.math.clamp(wanted, 0, self.limitOf(axis, self.widget.contentRect().size()));
    self.offset[@backingInt(axis)].start(target, if (is_smooth) self.widget.ui.theme.metrics.slide_seconds else 0);
    self.widget.relayout();
    if (is_smooth) self.widget.animate();
}

fn limitOf(self: *const ScrollView, axis: Axis, view: Size) f32 {
    const scrolls = if (axis == .horizontal) self.options.horizontal else self.options.vertical;
    return if (scrolls) @max(0, self.content.along(axis) - view.along(axis)) else 0;
}

fn along(point: Point, axis: Axis) f32 {
    return if (axis == .horizontal) point.x else point.y;
}
