//! Text cut into lines, and the map between bytes and places. Built once per change of the text, its style or its width.
//!
//! Positions are byte offsets on the borders of characters. Wrapping happens after spaces, or inside a word that is
//! wider than the line.

const Paragraph = @This();

const std = @import("std");
const geometry = @import("../geometry.zig");
const Font = @import("Font.zig");
const Point = geometry.Point;
const Rect = geometry.Rect;

allocator: std.mem.Allocator,
font: *const Font,
/// Of the font, in device pixels: what `GlyphCache` wants.
pixels: u16,
/// One per character that shows, in order.
glyphs: std.ArrayList(Glyph) = .empty,
/// At least one, also for empty text.
lines: std.ArrayList(Line) = .empty,
line_height: f32,
/// The widest line by all lines, in logical pixels like everything here.
size: geometry.Size = .{},

/// One character, where it is on its line.
pub const Glyph = struct {
    codepoint: u21,
    /// Its first byte.
    byte: u32,
    /// The pen, from the left of the paragraph.
    x: f32,
    advance: f32,
};

/// A row of glyphs. `x` and `y` are its top left, from the paragraph's.
pub const Line = struct {
    first_glyph: u32,
    glyph_count: u32 = 0,
    /// Its bytes, without the line break.
    start: u32,
    end: u32,
    x: f32 = 0,
    y: f32,
    width: f32 = 0,
};

/// How the text is set.
pub const Style = struct {
    font: *const Font,
    size: f32 = 14,
    /// Device pixels per logical one. Glyphs are placed for it, so build again when it changes.
    scale: f32 = 1,
    /// Where lines wrap. Infinite for never.
    width: f32 = std.math.inf(f32),
    alignment: Alignment = .left,
    line_spacing: f32 = 1,
};

/// Of lines to each other: against the wrapping width when there is one, or else the widest line.
pub const Alignment = enum { left, center, right };

pub fn init(allocator: std.mem.Allocator, text: []const u8, style: Style) std.mem.Allocator.Error!Paragraph {
    const pixels: u16 = @intFromFloat(std.math.clamp(@round(style.size * style.scale), 1, 512));
    const line_height = @round(style.font.metrics(pixels).line_height * style.line_spacing) / style.scale;
    var self: Paragraph = .{ .allocator = allocator, .font = style.font, .pixels = pixels, .line_height = line_height };
    errdefer self.deinit();
    try self.lines.append(allocator, .{ .first_glyph = 0, .start = 0, .end = 0, .y = 0 });

    var at: usize = 0;
    var x: f32 = 0;
    var previous: ?u21 = null;
    // The glyph after the last space of this line: where it may break.
    var break_at: ?u32 = null;
    while (at < text.len) {
        const byte: u32 = @intCast(at);
        const codepoint = decode(text, &at);
        if (codepoint == '\n') {
            self.endLine(byte);
            try self.startLine(@intCast(self.glyphs.items.len), @intCast(at));
            x = 0;
            previous = null;
            break_at = null;
            continue;
        }
        if (previous) |left| x += style.font.kerning(left, codepoint, pixels) / style.scale;
        previous = codepoint;
        const advance = style.font.advance(codepoint, pixels) / style.scale;
        const index: u32 = @intCast(self.glyphs.items.len);
        try self.glyphs.append(allocator, .{ .codepoint = codepoint, .byte = byte, .x = x, .advance = advance });
        x += advance;
        if (codepoint == ' ') {
            // Spaces hang over the end of a line rather than start the next one.
            break_at = index + 1;
            continue;
        }
        const line = &self.lines.items[self.lines.items.len - 1];
        // A little more, or a line measured as this wide would wrap by a rounding error.
        if (x <= style.width + 0.01 or index == line.first_glyph) continue;
        const cut = break_at orelse index;
        const moved = self.glyphs.items[cut..];
        self.endLine(moved[0].byte);
        const back = moved[0].x;
        for (moved) |*glyph| glyph.x -= back;
        x -= back;
        try self.startLine(cut, moved[0].byte);
        break_at = null;
    }
    self.endLine(@intCast(text.len));

    self.size.height = line_height * @as(f32, @floatFromInt(self.lines.items.len));
    for (self.lines.items) |line| self.size.width = @max(self.size.width, line.width);
    const box = if (std.math.isInf(style.width)) self.size.width else style.width;
    for (self.lines.items) |*line| line.x = switch (style.alignment) {
        .left => 0,
        .center => (box - line.width) / 2,
        .right => box - line.width,
    };
    return self;
}

pub fn deinit(self: *Paragraph) void {
    self.glyphs.deinit(self.allocator);
    self.lines.deinit(self.allocator);
    self.* = undefined;
}

/// The glyphs of one of `lines`, from left to right.
pub fn glyphsOf(self: *const Paragraph, line: Line) []const Glyph {
    return self.glyphs.items[line.first_glyph..][0..line.glyph_count];
}

/// The border between characters nearest to `point`: where a click puts the caret.
pub fn byteAt(self: *const Paragraph, point: Point) u32 {
    const row = std.math.clamp(@floor(point.y / self.line_height), 0, @as(f32, @floatFromInt(self.lines.items.len - 1)));
    const line = self.lines.items[@intFromFloat(row)];
    for (self.glyphsOf(line)) |glyph| if (point.x < line.x + glyph.x + glyph.advance / 2) return glyph.byte;
    return line.end;
}

/// Where the caret stands before `byte`: a rectangle without a width.
pub fn caret(self: *const Paragraph, byte: u32) Rect {
    const line = self.lineOf(byte);
    const x = line.x + self.offsetIn(line, byte);
    return .{ .min = .{ .x = x, .y = line.y }, .max = .{ .x = x, .y = line.y + self.line_height } };
}

/// What to highlight on `line` for the bytes from `start` to `end`. Null when the line has none of them.
pub fn selectionOn(self: *const Paragraph, line: Line, start: u32, end: u32) ?Rect {
    const from = @max(start, line.start);
    const to = @min(end, line.end);
    if (from >= to) return null;
    return .{
        .min = .{ .x = line.x + self.offsetIn(line, from), .y = line.y },
        .max = .{ .x = line.x + self.offsetIn(line, to), .y = line.y + self.line_height },
    };
}

fn lineOf(self: *const Paragraph, byte: u32) Line {
    var i = self.lines.items.len;
    while (i > 1) {
        i -= 1;
        if (self.lines.items[i].start <= byte) return self.lines.items[i];
    }
    return self.lines.items[0];
}

fn offsetIn(self: *const Paragraph, line: Line, byte: u32) f32 {
    const glyphs = self.glyphsOf(line);
    for (glyphs) |glyph| if (glyph.byte >= byte) return glyph.x;
    return if (glyphs.len == 0) 0 else glyphs[glyphs.len - 1].x + glyphs[glyphs.len - 1].advance;
}

fn startLine(self: *Paragraph, first_glyph: u32, start: u32) std.mem.Allocator.Error!void {
    const y = self.line_height * @as(f32, @floatFromInt(self.lines.items.len));
    try self.lines.append(self.allocator, .{ .first_glyph = first_glyph, .start = start, .end = start, .y = y });
}

/// The glyphs of the last line are those whose bytes come before `end`.
fn endLine(self: *Paragraph, end: u32) void {
    const line = &self.lines.items[self.lines.items.len - 1];
    line.end = end;
    const rest = self.glyphs.items[line.first_glyph..];
    while (line.glyph_count < rest.len and rest[line.glyph_count].byte < end) line.glyph_count += 1;
    // Spaces at the end have a place for the caret, but no width.
    var i = line.glyph_count;
    while (i > 0) {
        i -= 1;
        if (rest[i].codepoint == ' ') continue;
        line.width = rest[i].x + rest[i].advance;
        break;
    }
}

/// The character at `at.*`, which moves past it. A malformed one takes one byte and gives U+FFFD, so a loop ends.
fn decode(text: []const u8, at: *usize) u21 {
    const len = std.unicode.utf8ByteSequenceLength(text[at.*]) catch 1;
    if (at.* + len <= text.len) {
        if (std.unicode.utf8Decode(text[at.*..][0..len])) |codepoint| {
            at.* += len;
            return codepoint;
        } else |_| {} // malformed
    }
    at.* += 1;
    return std.unicode.replacement_character;
}

test "lines break after spaces, on newlines and inside long words" {
    const font: Font = .builtin;
    // Every "m" is as wide as another.
    const m = font.advance('m', 16);
    var paragraph: Paragraph = try .init(std.testing.allocator, "mm mmm\nm\nmmmmm", .{ .font = &font, .size = 16, .width = 4 * m });
    defer paragraph.deinit();
    const expected = [_][]const u8{ "mm ", "mmm", "m", "mmmm", "m" };
    try std.testing.expectEqual(expected.len, paragraph.lines.items.len);
    for (expected, paragraph.lines.items) |text, line| try std.testing.expectEqualStrings(text, "mm mmm\nm\nmmmmm"[line.start..line.end]);
    try std.testing.expectEqual(2 * m, paragraph.lines.items[0].width);
    try std.testing.expectEqual(4 * m, paragraph.size.width);
}

test "a byte leads to its place and back" {
    const text = "aé\n\u{4e2d}\xffz";
    var paragraph: Paragraph = try .init(std.testing.allocator, text, .{ .font = &.builtin, .size = 16 });
    defer paragraph.deinit();
    for ([_]u32{ 0, 1, 3, 4, 7, 8, 9 }) |byte| {
        const caret_rect = paragraph.caret(byte);
        try std.testing.expectEqual(byte, paragraph.byteAt(.{ .x = caret_rect.min.x + 0.1, .y = caret_rect.min.y + 1 }));
    }
    const line = paragraph.lines.items[0];
    try std.testing.expectEqual(line.width, paragraph.selectionOn(line, 0, 9).?.max.x);
    try std.testing.expectEqual(null, paragraph.selectionOn(line, 4, 9));
}
