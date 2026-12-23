//! A typeface: which glyph a character is, how wide, and what it looks like. It never changes, so one font serves
//! every size and interface. `GlyphCache` keeps the pictures.
//!
//! Characters map to glyphs one to one, with kerning: right for Latin, Greek and Cyrillic. Scripts that join or reorder
//! letters need shaping, which is not here: see docs/LATER.md.
//!
//! Watch out
//! - stb_truetype trusts its input: only load fonts that ship with the app.

const Font = @This();

const std = @import("std");
const bitmap_font = @import("bitmap_font.zig");
const stb = @import("stb.zig");

/// Null for the built-in face.
outline: ?*Outline,

const Outline = struct { info: stb.FontInfo, bytes: []u8 };

/// The engine's own small face: ASCII, and nothing to load. It grows by whole steps of 16 pixels.
pub const builtin: Font = .{ .outline = null };

pub const Error = error{
    /// Not TrueType or OpenType.
    InvalidFont,
} || std.mem.Allocator.Error;

/// A `.ttf`, `.otf` or `.ttc` (its first face). The bytes are copied. End it with `deinit`.
pub fn init(allocator: std.mem.Allocator, bytes: []const u8) Error!Font {
    const outline = try allocator.create(Outline);
    errdefer allocator.destroy(outline);
    outline.bytes = try allocator.dupe(u8, bytes);
    errdefer allocator.free(outline.bytes);
    // stb reads the table directory before it checks anything.
    const start = if (bytes.len < 12) -1 else stb.stbtt_GetFontOffsetForIndex(outline.bytes.ptr, 0);
    if (start < 0 or stb.stbtt_InitFont(&outline.info, outline.bytes.ptr, start) == 0) return error.InvalidFont;
    return .{ .outline = outline };
}

pub fn deinit(self: *Font, allocator: std.mem.Allocator) void {
    if (self.outline) |outline| {
        allocator.free(outline.bytes);
        allocator.destroy(outline);
    }
    self.* = undefined;
}

/// Of lines, in pixels.
pub const Metrics = struct {
    /// From the top of a line to its baseline.
    ascent: f32,
    /// From one line to the next.
    line_height: f32,
};

/// `size` counts pixels from the highest ascender to the lowest descender, here and below.
pub fn metrics(self: Font, size: u16) Metrics {
    const outline = self.outline orelse {
        const step: f32 = @floatFromInt(builtinStep(size));
        return .{ .ascent = bitmap_font.baseline * step, .line_height = (bitmap_font.height + 2) * step };
    };
    var ascent: c_int = 0;
    var descent: c_int = 0;
    var gap: c_int = 0;
    stb.stbtt_GetFontVMetrics(&outline.info, &ascent, &descent, &gap);
    const scale = outlineScale(outline, size);
    return .{
        .ascent = @round(@as(f32, @floatFromInt(ascent)) * scale),
        .line_height = @round(@as(f32, @floatFromInt(ascent - descent + gap)) * scale),
    };
}

/// From the character's pen position to the next one's.
pub fn advance(self: Font, codepoint: u21, size: u16) f32 {
    const outline = self.outline orelse {
        const width = inkWidth(builtinRows(codepoint));
        return @floatFromInt((if (width == 0) 5 else width + 2) * builtinStep(size));
    };
    var units: c_int = 0;
    var bearing: c_int = 0;
    stb.stbtt_GetGlyphHMetrics(&outline.info, outlineGlyph(outline, codepoint), &units, &bearing);
    return @as(f32, @floatFromInt(units)) * outlineScale(outline, size);
}

/// To add to the advance of `left` when `right` follows it.
pub fn kerning(self: Font, left: u21, right: u21, size: u16) f32 {
    const outline = self.outline orelse return 0;
    const units = stb.stbtt_GetGlyphKernAdvance(&outline.info, outlineGlyph(outline, left), outlineGlyph(outline, right));
    return @as(f32, @floatFromInt(units)) * outlineScale(outline, size);
}

/// The pixels a glyph covers, relative to the pen at the top of the line.
pub const Box = struct { x: i32, y: i32, width: u32, height: u32 };

/// Where the glyph's picture goes. Empty for a space.
pub fn box(self: Font, codepoint: u21, size: u16) Box {
    const outline = self.outline orelse {
        const width = inkWidth(builtinRows(codepoint));
        const step = builtinStep(size);
        return .{ .x = 0, .y = 0, .width = width * step, .height = if (width == 0) 0 else bitmap_font.height * step };
    };
    const scale = outlineScale(outline, size);
    var x0: c_int = 0;
    var y0: c_int = 0;
    var x1: c_int = 0;
    var y1: c_int = 0;
    stb.stbtt_GetGlyphBitmapBox(&outline.info, outlineGlyph(outline, codepoint), scale, scale, &x0, &y0, &x1, &y1);
    const ascent: i32 = @intFromFloat(self.metrics(size).ascent);
    return .{ .x = x0, .y = ascent + y0, .width = @intCast(@max(x1 - x0, 0)), .height = @intCast(@max(y1 - y0, 0)) };
}

/// Writes the coverage of `box` into `out`, whose rows are `stride` apart.
pub fn rasterize(self: Font, codepoint: u21, size: u16, area: Box, out: []u8, stride: usize) void {
    if (area.width == 0 or area.height == 0) return;
    std.debug.assert(out.len >= (area.height - 1) * stride + area.width);
    if (self.outline) |outline| {
        const scale = outlineScale(outline, size);
        const glyph = outlineGlyph(outline, codepoint);
        stb.stbtt_MakeGlyphBitmap(&outline.info, out.ptr, @intCast(area.width), @intCast(area.height), @intCast(stride), scale, scale, glyph);
        return;
    }
    const rows = builtinRows(codepoint);
    const step = builtinStep(size);
    for (0..area.height) |y| for (0..area.width) |x| {
        const is_inked = rows[y / step] & (@as(u8, 0x80) >> @intCast(x / step)) != 0;
        out[y * stride + x] = if (is_inked) 255 else 0;
    };
}

fn outlineScale(outline: *const Outline, size: u16) f32 {
    return stb.stbtt_ScaleForPixelHeight(&outline.info, @floatFromInt(size));
}

/// Glyph 0 is what the font shows for a character it does not have.
fn outlineGlyph(outline: *const Outline, codepoint: u21) c_int {
    return stb.stbtt_FindGlyphIndex(&outline.info, codepoint);
}

fn builtinRows(codepoint: u21) *const [bitmap_font.height]u8 {
    return bitmap_font.rows(codepoint) orelse bitmap_font.rows('?').?;
}

/// Pixels of the screen per pixel of the face.
fn builtinStep(size: u16) u32 {
    return @max(1, (@as(u32, size) + bitmap_font.height / 2) / bitmap_font.height);
}

/// The face is proportional: a glyph is as wide as its ink.
fn inkWidth(rows: *const [bitmap_font.height]u8) u32 {
    var ink: u8 = 0;
    for (rows) |row| ink |= row;
    return if (ink == 0) 0 else 8 - @as(u32, @ctz(ink));
}

test "what is not a font is refused" {
    try std.testing.expectError(error.InvalidFont, init(std.testing.allocator, "not a font at all"));
}
