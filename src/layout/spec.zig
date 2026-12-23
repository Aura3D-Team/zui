//! What a widget may ask for. Layout has two passes: `measure(space) -> Size` asks how big it wants to be, and
//! `arrange(rect)` tells it what it got.

const std = @import("std");
const geometry = @import("../geometry.zig");
const Size = geometry.Size;

/// The size on one axis.
pub const Length = union(enum) {
    /// As big as the content.
    auto,
    /// Exactly this many logical pixels.
    px: f32,
    /// Of the space the parent offers. Where that has no end, as inside a scroll view, it is `auto`.
    percent: f32,
    /// A share of what the others leave over, by weight. Where that has no end, it is `auto`.
    fill: f32,

    /// Null when the content decides.
    pub fn resolve(length: Length, available: f32) ?f32 {
        return switch (length) {
            .auto => null,
            .px => |pixels| pixels,
            .percent => |percent| if (std.math.isInf(available)) null else available * percent / 100,
            .fill => if (std.math.isInf(available)) null else available,
        };
    }
};

/// Where a widget goes in the space it got, when it needs less.
pub const Alignment = enum {
    start,
    center,
    end,
    /// Takes all of it, unless its `Length` is `px` or `percent`.
    stretch,

    /// Where something `length` long begins inside `available`.
    pub fn offset(alignment: Alignment, available: f32, length: f32) f32 {
        const spare = @max(0, available - length);
        return switch (alignment) {
            .start, .stretch => 0,
            .center => spare / 2,
            .end => spare,
        };
    }
};

/// Everything about a widget's own size and place.
pub const Spec = struct {
    width: Length = .auto,
    height: Length = .auto,
    min: Size = .{},
    max: Size = .unbounded,
    /// Between the widget and its neighbours.
    margin: geometry.Thickness = .{},
    /// Between the widget and its content.
    padding: geometry.Thickness = .{},
    horizontal: Alignment = .stretch,
    vertical: Alignment = .stretch,
    /// Where it is in a `widgets.Grid`.
    cell: Cell = .{},

    /// Counts from 0, from the top left.
    pub const Cell = struct { row: u16 = 0, column: u16 = 0, row_span: u16 = 1, column_span: u16 = 1 };

    /// The width or the height, by the axis.
    pub fn length(self: *const Spec, axis: geometry.Axis) Length {
        return switch (axis) {
            .horizontal => self.width,
            .vertical => self.height,
        };
    }

    /// `min` wins over `max`.
    pub fn clamp(self: *const Spec, size: Size) Size {
        return size.min(self.max).max(self.min);
    }
};
