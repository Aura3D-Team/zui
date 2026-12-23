//! The pictures of glyphs, each drawn once into one shared texture of coverage: `r8_unorm`, `size` texels on a side. A
//! new character costs a few hundred bytes of upload, never a new texture. Interfaces that share a renderer can share
//! one.
//!
//! When it is full it starts over: `generation` changes, and what was painted before has to be painted again. `Ui`
//! takes care of that itself.

const GlyphCache = @This();

const std = @import("std");
const Font = @import("Font.zig");

/// Texels on a side.
pub const size = 1024;
/// Empty texels between glyphs, so filtering never reaches a neighbor.
const padding = 1;

allocator: std.mem.Allocator,
/// `size` squared, row by row.
coverage: []u8,
glyphs: std.AutoHashMapUnmanaged(Key, Glyph) = .empty,
/// Glyphs go left to right, in rows as high as their tallest one.
shelf: Shelf = .{},
/// Grows when every earlier `Glyph` stops being right.
generation: u32 = 0,
/// Grows with every change of `coverage`.
revision: u32 = 1,
/// The rows that changed since `clean_revision`, half open.
dirty: [2]u32 = .{ 0, 0 },
clean_revision: u32 = 0,

const Key = struct { outline: ?*anyopaque, codepoint: u21, size: u16 };
const Shelf = struct { x: u32 = padding, y: u32 = padding, height: u32 = 0 };

/// Where a glyph's picture is, and where it goes.
pub const Glyph = struct {
    /// In texels.
    x: u32,
    y: u32,
    /// As big on the screen as in the texture. A space has no width.
    box: Font.Box,
};

pub fn init(allocator: std.mem.Allocator) std.mem.Allocator.Error!GlyphCache {
    const coverage = try allocator.alloc(u8, size * size);
    @memset(coverage, 0);
    return .{ .allocator = allocator, .coverage = coverage };
}

pub fn deinit(self: *GlyphCache) void {
    self.glyphs.deinit(self.allocator);
    self.allocator.free(self.coverage);
    self.* = undefined;
}

/// Draws the glyph the first time. Null for one too large for the texture, or without memory.
pub fn get(self: *GlyphCache, font: *const Font, codepoint: u21, pixels: u16) ?Glyph {
    const entry = self.glyphs.getOrPut(self.allocator, .{ .outline = font.outline, .codepoint = codepoint, .size = pixels }) catch return null;
    if (entry.found_existing) return entry.value_ptr.*;
    const box = font.box(codepoint, pixels);
    if (@max(box.width, box.height) + 2 * padding > size) {
        self.glyphs.removeByPtr(entry.key_ptr);
        return null;
    }
    const x, const y = self.reserve(box) orelse {
        self.clear();
        return self.get(font, codepoint, pixels);
    };
    font.rasterize(codepoint, pixels, box, self.coverage[y * size + x ..], size);
    entry.value_ptr.* = .{ .x = x, .y = y, .box = box };
    return entry.value_ptr.*;
}

/// Whole rows of the texture, tightly packed.
pub const Upload = struct { row: u32, count: u32, texels: []const u8 };

/// What a texture last brought up to date at `revision.*` lacks, or null when it is current. Several textures may
/// follow one cache: each keeps its own revision, 0 for a new texture.
pub fn upload(self: *GlyphCache, revision: *u32) ?Upload {
    if (revision.* == self.revision) return null;
    // The dirty rows are for whoever saw the last clean state. Another gets everything.
    const rows: [2]u32 = if (revision.* == self.clean_revision and revision.* != 0) self.dirty else .{ 0, size };
    revision.* = self.revision;
    self.clean_revision = self.revision;
    self.dirty = .{ size, 0 };
    return .{ .row = rows[0], .count = rows[1] - rows[0], .texels = self.coverage[rows[0] * size .. rows[1] * size] };
}

fn clear(self: *GlyphCache) void {
    self.glyphs.clearRetainingCapacity();
    @memset(self.coverage, 0);
    self.shelf = .{};
    self.generation +%= 1;
    self.touch(0, size);
}

fn reserve(self: *GlyphCache, box: Font.Box) ?[2]u32 {
    if (box.width == 0 or box.height == 0) return .{ 0, 0 };
    var shelf = self.shelf;
    if (shelf.x + box.width + padding > size) shelf = .{ .y = shelf.y + shelf.height + padding };
    if (shelf.y + box.height + padding > size) return null;
    const at: [2]u32 = .{ shelf.x, shelf.y };
    shelf.x += box.width + padding;
    shelf.height = @max(shelf.height, box.height);
    self.shelf = shelf;
    self.touch(at[1], at[1] + box.height);
    return at;
}

fn touch(self: *GlyphCache, from: u32, to: u32) void {
    self.dirty = .{ @min(self.dirty[0], from), @max(self.dirty[1], to) };
    self.revision +%= 1;
}

test "a full cache starts over" {
    var cache: GlyphCache = try .init(std.testing.allocator);
    defer cache.deinit();
    const font: Font = .builtin;
    var pixels: u16 = 16;
    while (cache.generation == 0) : (pixels += 16) for ("sphinx of black quartz") |letter| {
        try std.testing.expect(cache.get(&font, letter, pixels) != null);
    };
    try std.testing.expect(pixels < 1024);
    const glyph = cache.get(&font, 'A', 16) orelse return error.TestUnexpectedResult;
    try std.testing.expectEqual(16, glyph.box.height);
}

test "each texture gets what it lacks" {
    var cache: GlyphCache = try .init(std.testing.allocator);
    defer cache.deinit();
    var first: u32 = 0;
    var second: u32 = 0;
    _ = cache.get(&.builtin, 'a', 16);
    try std.testing.expectEqual(size, cache.upload(&first).?.count);
    try std.testing.expectEqual(null, cache.upload(&first));
    _ = cache.get(&.builtin, 'b', 16);
    try std.testing.expectEqual(16, cache.upload(&first).?.count);
    try std.testing.expectEqual(size, cache.upload(&second).?.count);
}
