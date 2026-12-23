//! What widgets paint into: one array of rectangles in paint order, solid, glyphs or images, in the form a GPU reads.
//! Logical pixels come in and device pixels are stored, so this is the only place that knows the scale.
//!
//! A renderer draws the `instances` of each batch in one call, in this order and blended: `one, one_minus_src_alpha`.
//! Glyphs come from the texture of `glyphs`.
//!
//! It also works without a `Ui`, for debug text over a game: `begin`, then `rect` and `string`.

const List = @This();

const std = @import("std");
const geometry = @import("../geometry.zig");
const Color = @import("../color.zig").Color;
const text_types = @import("../text.zig");
const Font = text_types.Font;
const GlyphCache = text_types.GlyphCache;
const Paragraph = text_types.Paragraph;
const Point = geometry.Point;
const Rect = geometry.Rect;

allocator: std.mem.Allocator,
glyphs: *GlyphCache,
instances: std.ArrayList(Instance) = .empty,
/// Where the image changes. Solid rectangles and glyphs fit in any batch.
batches: std.ArrayList(Batch) = .empty,
scale: f32 = 1,
/// Nothing outside is drawn. `clipTo` narrows it.
clip: Rect = .{},
/// Grows with every `begin`: a renderer that kept the last instances on the GPU knows whether they are still right.
version: u64 = 0,
/// Of `glyphs` at `begin`. When it changed since, the glyphs in `instances` are gone: paint again.
generation: u32 = 0,

/// A texture of the app. The renderer's `Painter.image` makes one from its own handle.
pub const Image = enum(u32) { _ };

/// `count` instances from `first` on, that need at most this image.
pub const Batch = struct { image: ?Image, first: u32, count: u32 };

/// One rectangle, in device pixels. A contract with the shaders that draw it: change it on purpose.
pub const Instance = extern struct {
    /// left, top, right, bottom
    rect: [4]f32,
    clip: [4]f32,
    /// Linear, multiplied by alpha.
    fill: [4]f16,
    detail: extern union {
        /// Of a solid one: the border's color.
        border: [4]f16,
        /// Of a glyph or an image: left, top, right, bottom in its texture, from 0 to 1, times `uv_one`.
        uv: [4]u16,
    },
    /// top left, top right, bottom right, bottom left
    radii: [4]f16 = @splat(0),
    /// The border lies inside the rectangle.
    border_width: f32 = 0,
    kind: enum(u32) { solid, glyph, image },

    comptime {
        // As WGSL lays out an array of it.
        std.debug.assert(@sizeOf(Instance) == 64);
    }
};

/// A power of two, so the borders of glyphs are exact.
pub const uv_one = 1 << 15;

/// How a rectangle is filled and framed.
pub const Look = struct {
    fill: Color = .transparent,
    border: Color = .transparent,
    border_width: f32 = 0,
    /// Never more than half of the shorter side, so a large one makes a pill or a circle.
    radii: geometry.Corners = .{},
};

/// `glyphs` must outlive the list.
pub fn init(allocator: std.mem.Allocator, glyphs: *GlyphCache) List {
    return .{ .allocator = allocator, .glyphs = glyphs };
}

pub fn deinit(self: *List) void {
    self.instances.deinit(self.allocator);
    self.batches.deinit(self.allocator);
}

/// Empties the list. `surface` is all there is to draw on.
pub fn begin(self: *List, surface: Rect, scale: f32) void {
    self.instances.clearRetainingCapacity();
    self.batches.clearRetainingCapacity();
    self.generation = self.glyphs.generation;
    self.version += 1;
    self.scale = scale;
    self.clip = surface;
}

/// Adds a rectangle, unless nothing of it can be seen.
pub fn rect(self: *List, bounds: Rect, look: Look) std.mem.Allocator.Error!void {
    const has_border = look.border_width > 0 and look.border.a > 0;
    if (look.fill.a <= 0 and !has_border) return;
    const pixels = bounds.scale(self.scale).round();
    try self.add(pixels, null, .{
        .rect = undefined,
        .clip = undefined,
        .fill = half(look.fill),
        .detail = .{ .border = if (has_border) half(look.border) else @splat(0) },
        .radii = self.radiiOf(pixels, look.radii),
        // At least one pixel, or it would fade away on small scales.
        .border_width = if (has_border) @max(1, @round(look.border_width * self.scale)) else 0,
        .kind = .solid,
    });
}

/// Multiplies the texels of an image.
pub const Tint = struct {
    color: Color = .linear(1, 1, 1, 1),
    /// The part to show, from 0 to 1.
    source: Rect = .{ .max = .{ .x = 1, .y = 1 } },
    radii: geometry.Corners = .{},
};

/// Adds an image, stretched over `bounds`. What it multiplies and which part it shows are in `tint`.
pub fn image(self: *List, which: Image, bounds: Rect, tint: Tint) std.mem.Allocator.Error!void {
    const pixels = bounds.scale(self.scale).round();
    try self.add(pixels, which, .{
        .rect = undefined,
        .clip = undefined,
        .fill = half(tint.color),
        .detail = .{ .uv = uvOf(tint.source) },
        .radii = self.radiiOf(pixels, tint.radii),
        .kind = .image,
    });
}

/// A triangle that fills `bounds`, pointing right or down.
pub fn arrow(self: *List, bounds: Rect, direction: enum { right, down }, color: Color) std.mem.Allocator.Error!void {
    // One bar per pixel of its length, each two shorter than the one before.
    const pixel = 1 / self.scale;
    const length = bounds.size().width;
    var at: f32 = 0;
    while (at < length / 2) : (at += pixel) {
        const quarter = length / 4 + at;
        try self.rect(switch (direction) {
            .right => .{ .min = .{ .x = bounds.min.x + quarter, .y = bounds.min.y + at }, .max = .{ .x = bounds.min.x + quarter + pixel, .y = bounds.max.y - at } },
            .down => .{ .min = .{ .x = bounds.min.x + at, .y = bounds.min.y + quarter }, .max = .{ .x = bounds.max.x - at, .y = bounds.min.y + quarter + pixel } },
        }, .{ .fill = color });
    }
}

/// `origin` is the paragraph's top left. It has to be made for the scale of this list.
pub fn text(self: *List, paragraph: *const Paragraph, origin: Point, color: Color) std.mem.Allocator.Error!void {
    if (color.a <= 0) return;
    const fill = half(color);
    for (paragraph.lines.items) |line| {
        const top = origin.y + line.y;
        if (top > self.clip.max.y or top + paragraph.line_height < self.clip.min.y) continue;
        for (paragraph.glyphsOf(line)) |glyph| {
            const picture = self.glyphs.get(paragraph.font, glyph.codepoint, paragraph.pixels) orelse continue;
            const box = picture.box;
            const pen: Point = .{ .x = origin.x + line.x + glyph.x, .y = top };
            // Whole pixels, or small text blurs.
            const at = pen.scale(self.scale);
            const min: Point = .{ .x = @round(at.x) + @as(f32, @floatFromInt(box.x)), .y = @round(at.y) + @as(f32, @floatFromInt(box.y)) };
            const extent: geometry.Size = .{ .width = @floatFromInt(box.width), .height = @floatFromInt(box.height) };
            const texel: Point = .{ .x = @floatFromInt(picture.x), .y = @floatFromInt(picture.y) };
            try self.add(.fromSize(min, extent), null, .{
                .rect = undefined,
                .clip = undefined,
                .fill = fill,
                .detail = .{ .uv = uvOf(Rect.fromSize(texel, extent).scale(1.0 / @as(f32, GlyphCache.size))) },
                .kind = .glyph,
            });
        }
    }
}

/// Text that is laid out for this one time. Returns its size.
pub fn string(self: *List, font: *const Font, bytes: []const u8, origin: Point, size: f32, color: Color) std.mem.Allocator.Error!geometry.Size {
    var paragraph: Paragraph = try .init(self.allocator, bytes, .{ .font = font, .size = size, .scale = self.scale });
    defer paragraph.deinit();
    try self.text(&paragraph, origin, color);
    return paragraph.size;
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

fn add(self: *List, pixels: Rect, which: ?Image, instance: Instance) std.mem.Allocator.Error!void {
    const clip = self.clip.scale(self.scale).round();
    if (pixels.intersect(clip).isEmpty()) return;
    try self.batches.ensureUnusedCapacity(self.allocator, 1);
    const placed = try self.instances.addOne(self.allocator);
    placed.* = instance;
    placed.rect = edges(pixels);
    placed.clip = edges(clip);

    if (self.batches.items.len > 0) {
        const last = &self.batches.items[self.batches.items.len - 1];
        if (which == null or last.image == null or last.image == which) {
            last.image = last.image orelse which;
            last.count += 1;
            return;
        }
    }
    self.batches.appendAssumeCapacity(.{ .image = which, .first = @intCast(self.instances.items.len - 1), .count = 1 });
}

fn radiiOf(self: *const List, pixels: Rect, radii: geometry.Corners) [4]f16 {
    const size = pixels.size();
    const largest = @min(size.width, size.height) / 2;
    return .{
        @floatCast(@min(radii.top_left * self.scale, largest)),
        @floatCast(@min(radii.top_right * self.scale, largest)),
        @floatCast(@min(radii.bottom_right * self.scale, largest)),
        @floatCast(@min(radii.bottom_left * self.scale, largest)),
    };
}

fn uvOf(source: Rect) [4]u16 {
    var uv: [4]u16 = undefined;
    for (&uv, edges(source)) |*out, edge| out.* = @intFromFloat(@round(std.math.clamp(edge, 0, 1) * uv_one));
    return uv;
}

fn edges(of: Rect) [4]f32 {
    return .{ of.min.x, of.min.y, of.max.x, of.max.y };
}

fn half(color: Color) [4]f16 {
    return .{ @floatCast(color.r), @floatCast(color.g), @floatCast(color.b), @floatCast(color.a) };
}

test "only another image starts a batch" {
    const allocator = std.testing.allocator;
    var glyphs: GlyphCache = try .init(allocator);
    defer glyphs.deinit();
    var list: List = .init(allocator, &glyphs);
    defer list.deinit();
    list.begin(.fromSize(.{}, .{ .width = 100, .height = 100 }), 1);
    const box: Rect = .fromSize(.{}, .{ .width = 10, .height = 10 });
    try list.rect(box, .{ .fill = .linear(1, 1, 1, 1) });
    _ = try list.string(&.builtin, "a b", .{}, 16, .linear(1, 1, 1, 1));
    try list.image(@fromBackingInt(1), box, .{});
    try std.testing.expectEqual(1, list.batches.items.len);
    try std.testing.expectEqual(4, list.batches.items[0].count); // the space draws nothing
    try list.image(@fromBackingInt(2), box, .{});
    try std.testing.expectEqual(2, list.batches.items.len);
}
