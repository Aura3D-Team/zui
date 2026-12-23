//! Points, sizes and rectangles. `f32`, with Y pointing down.

const std = @import("std");

pub const Axis = enum { horizontal, vertical };

/// A place, or the way from one place to another.
pub const Point = struct {
    x: f32 = 0,
    y: f32 = 0,

    /// Both, on each axis.
    pub fn add(a: Point, b: Point) Point {
        return .{ .x = a.x + b.x, .y = a.y + b.y };
    }

    /// The way from `b` to `a`.
    pub fn sub(a: Point, b: Point) Point {
        return .{ .x = a.x - b.x, .y = a.y - b.y };
    }

    /// Both coordinates times `by`.
    pub fn scale(point: Point, by: f32) Point {
        return .{ .x = point.x * by, .y = point.y * by };
    }

    /// In a straight line.
    pub fn distance(a: Point, b: Point) f32 {
        return std.math.hypot(a.x - b.x, a.y - b.y);
    }
};

/// A width and a height.
pub const Size = struct {
    width: f32 = 0,
    height: f32 = 0,

    /// No limit: what a parent offers on an axis it is itself sized by.
    pub const unbounded: Size = .{ .width = std.math.inf(f32), .height = std.math.inf(f32) };

    /// `main` along `axis`, `cross` along the other one.
    pub fn fromAxes(axis: Axis, main: f32, cross: f32) Size {
        return switch (axis) {
            .horizontal => .{ .width = main, .height = cross },
            .vertical => .{ .width = cross, .height = main },
        };
    }

    /// The length on `axis`.
    pub fn along(size: Size, axis: Axis) f32 {
        return switch (axis) {
            .horizontal => size.width,
            .vertical => size.height,
        };
    }

    /// The length on the other axis.
    pub fn across(size: Size, axis: Axis) f32 {
        return size.along(if (axis == .horizontal) .vertical else .horizontal);
    }

    /// Both, on each axis.
    pub fn add(a: Size, b: Size) Size {
        return .{ .width = a.width + b.width, .height = a.height + b.height };
    }

    /// What is left of `a`, never below zero.
    pub fn sub(a: Size, b: Size) Size {
        return .{ .width = @max(0, a.width - b.width), .height = @max(0, a.height - b.height) };
    }

    /// The larger of both, on each axis.
    pub fn max(a: Size, b: Size) Size {
        return .{ .width = @max(a.width, b.width), .height = @max(a.height, b.height) };
    }

    /// The smaller of both, on each axis.
    pub fn min(a: Size, b: Size) Size {
        return .{ .width = @min(a.width, b.width), .height = @min(a.height, b.height) };
    }

    /// Both lengths times `by`.
    pub fn scale(size: Size, by: f32) Size {
        return .{ .width = size.width * by, .height = size.height * by };
    }
};

/// From its top left to its bottom right corner.
pub const Rect = struct {
    min: Point = .{},
    max: Point = .{},

    /// `extent` large, with its top left at `origin`.
    pub fn fromSize(origin: Point, extent: Size) Rect {
        return .{ .min = origin, .max = .{ .x = origin.x + extent.width, .y = origin.y + extent.height } };
    }

    /// Negative on an axis where it is inside out: see `isEmpty`.
    pub fn size(rect: Rect) Size {
        return .{ .width = rect.max.x - rect.min.x, .height = rect.max.y - rect.min.y };
    }

    /// The point in the middle.
    pub fn center(rect: Rect) Point {
        return rect.min.add(rect.max).scale(0.5);
    }

    /// A rectangle of `extent` in the middle of this one.
    pub fn centered(rect: Rect, extent: Size) Rect {
        return .fromSize(rect.center().sub(.{ .x = extent.width * 0.5, .y = extent.height * 0.5 }), extent);
    }

    /// Whether no point is inside. Also true for one that is inside out.
    pub fn isEmpty(rect: Rect) bool {
        return rect.max.x <= rect.min.x or rect.max.y <= rect.min.y;
    }

    /// The min edge is inside and the max edge is not, so two touching rectangles never share a point.
    pub fn contains(rect: Rect, point: Point) bool {
        return point.x >= rect.min.x and point.x < rect.max.x and point.y >= rect.min.y and point.y < rect.max.y;
    }

    /// What both cover. Empty when they do not touch.
    pub fn intersect(a: Rect, b: Rect) Rect {
        return .{
            .min = .{ .x = @max(a.min.x, b.min.x), .y = @max(a.min.y, b.min.y) },
            .max = .{ .x = @min(a.max.x, b.max.x), .y = @min(a.max.y, b.max.y) },
        };
    }

    /// `rect` without `by` on each side. Empty when there is not enough room, never inside out.
    pub fn inset(rect: Rect, by: Thickness) Rect {
        const origin: Point = .{ .x = rect.min.x + by.left, .y = rect.min.y + by.top };
        return .{ .min = origin, .max = .{
            .x = @max(origin.x, rect.max.x - by.right),
            .y = @max(origin.y, rect.max.y - by.bottom),
        } };
    }

    /// Larger by `by` on every side, or smaller when it is negative.
    pub fn grow(rect: Rect, by: f32) Rect {
        return .{
            .min = .{ .x = rect.min.x - by, .y = rect.min.y - by },
            .max = .{ .x = rect.max.x + by, .y = rect.max.y + by },
        };
    }

    /// As if the origin and the unit changed: for going between pixels and logical pixels.
    pub fn scale(rect: Rect, by: f32) Rect {
        return .{ .min = rect.min.scale(by), .max = rect.max.scale(by) };
    }

    /// On whole numbers, so edges are sharp. Only for pixels, when drawing: rounding in layout adds up to gaps.
    pub fn round(rect: Rect) Rect {
        return .{
            .min = .{ .x = @round(rect.min.x), .y = @round(rect.min.y) },
            .max = .{ .x = @round(rect.max.x), .y = @round(rect.max.y) },
        };
    }
};

/// One length per side: margin and padding.
pub const Thickness = struct {
    left: f32 = 0,
    top: f32 = 0,
    right: f32 = 0,
    bottom: f32 = 0,

    /// The same on every side.
    pub fn all(length: f32) Thickness {
        return .symmetric(length, length);
    }

    /// `horizontal` left and right, `vertical` above and below.
    pub fn symmetric(horizontal: f32, vertical: f32) Thickness {
        return .{ .left = horizontal, .top = vertical, .right = horizontal, .bottom = vertical };
    }

    /// Both sides of each axis together.
    pub fn size(by: Thickness) Size {
        return .{ .width = by.left + by.right, .height = by.top + by.bottom };
    }
};

/// One radius per corner.
pub const Corners = struct {
    top_left: f32 = 0,
    top_right: f32 = 0,
    bottom_right: f32 = 0,
    bottom_left: f32 = 0,

    /// The same for every corner.
    pub fn all(radius: f32) Corners {
        return .{ .top_left = radius, .top_right = radius, .bottom_right = radius, .bottom_left = radius };
    }
};
