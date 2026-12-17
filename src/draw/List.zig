//! What widgets paint into: one array of rectangles in paint order, in the form a GPU reads. Logical pixels come in and
//! device pixels are stored, so this is the only place that knows the scale.
//!
//! A renderer draws all `instances` in one call, in this order and blended: `one, one_minus_src_alpha`.

const List = @This();

const std = @import("std");
const geometry = @import("../geometry.zig");
const Color = @import("../color.zig").Color;
const Rect = geometry.Rect;

allocator: std.mem.Allocator,
instances: std.ArrayList(Instance) = .empty,
scale: f32 = 1,
/// Nothing outside is drawn. `clipTo` narrows it.
clip: Rect = .{},
/// Grows with every `begin`: a renderer that kept the last instances on the GPU knows whether they are still right.
version: u64 = 0,

/// One rectangle, in device pixels. A contract with the shaders that draw it: change it on purpose.
pub const Instance = extern struct {
    /// left, top, right, bottom
    rect: [4]f32,
    clip: [4]f32,
    /// Linear, multiplied by alpha.
    fill: [4]f16,
    border: [4]f16,
    /// top left, top right, bottom right, bottom left
    radii: [4]f16,
    /// The border lies inside the rectangle.
    border_width: f32,
    /// Keeps the size at 64 bytes, as WGSL lays out an array of it. Text will need it.
    unused: u32 = 0,

    comptime {
        std.debug.assert(@sizeOf(Instance) == 64);
    }
};

pub const Look = struct {
    fill: Color = .transparent,
    border: Color = .transparent,
    border_width: f32 = 0,
    /// Never more than half of the shorter side, so a large one makes a pill or a circle.
    radii: geometry.Corners = .{},
};

pub fn init(allocator: std.mem.Allocator) List {
    return .{ .allocator = allocator };
}

pub fn deinit(self: *List) void {
    self.instances.deinit(self.allocator);
}

/// Empties the list. `surface` is all there is to draw on.
pub fn begin(self: *List, surface: Rect, scale: f32) void {
    self.instances.clearRetainingCapacity();
    self.version += 1;
    self.scale = scale;
    self.clip = surface;
}

/// Adds a rectangle, unless nothing of it can be seen.
pub fn rect(self: *List, bounds: Rect, look: Look) std.mem.Allocator.Error!void {
    const has_border = look.border_width > 0 and look.border.a > 0;
    if (look.fill.a <= 0 and !has_border) return;
    const pixels = bounds.scale(self.scale).round();
    const clip = self.clip.scale(self.scale).round();
    if (pixels.intersect(clip).isEmpty()) return;

    const size = pixels.size();
    const largest = @min(size.width, size.height) / 2;
    const radii = look.radii;
    try self.instances.append(self.allocator, .{
        .rect = edges(pixels),
        .clip = edges(clip),
        .fill = half(look.fill),
        .border = if (has_border) half(look.border) else @splat(0),
        .radii = .{
            @floatCast(@min(radii.top_left * self.scale, largest)),
            @floatCast(@min(radii.top_right * self.scale, largest)),
            @floatCast(@min(radii.bottom_right * self.scale, largest)),
            @floatCast(@min(radii.bottom_left * self.scale, largest)),
        },
        // At least one pixel, or it would fade away on small scales.
        .border_width = if (has_border) @max(1, @round(look.border_width * self.scale)) else 0,
    });
}

/// Only what is inside `bounds` too is drawn from now on. Put the result back afterwards:
///
/// ```zig
/// const outside = list.clipTo(bounds);
/// defer list.clip = outside;
/// ```
pub fn clipTo(self: *List, bounds: Rect) Rect {
    defer self.clip = self.clip.intersect(bounds);
    return self.clip;
}

fn edges(of: Rect) [4]f32 {
    return .{ of.min.x, of.min.y, of.max.x, of.max.y };
}

fn half(color: Color) [4]f16 {
    return .{ @floatCast(color.r), @floatCast(color.g), @floatCast(color.b), @floatCast(color.a) };
}
