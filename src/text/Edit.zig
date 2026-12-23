//! One line of text being edited: the bytes, the selection and undo. It draws nothing and knows no keys.
//!
//! The selection goes from `anchor` to `caret`, in either order. Both are byte offsets on the borders of characters.

const Edit = @This();

const std = @import("std");
const Allocator = std.mem.Allocator;

allocator: Allocator,
bytes: std.ArrayList(u8) = .empty,
caret: u32 = 0,
anchor: u32 = 0,
max_bytes: usize = 1024,
undo_steps: std.ArrayList(Snapshot) = .empty,
redo_steps: std.ArrayList(Snapshot) = .empty,
/// Edits of one kind in a row are one step back.
last: Kind = .none,

const Snapshot = struct { bytes: []u8, caret: u32, anchor: u32 };
const Kind = enum { none, typing, deleting, other };
const max_steps = 100;

pub const Direction = enum { back, forward };
pub const Unit = enum { character, word, line };

pub fn deinit(self: *Edit) void {
    clear(self.allocator, &self.undo_steps);
    clear(self.allocator, &self.redo_steps);
    self.undo_steps.deinit(self.allocator);
    self.redo_steps.deinit(self.allocator);
    self.bytes.deinit(self.allocator);
}

/// Replaces everything, and forgets the history.
pub fn set(self: *Edit, text: []const u8) Allocator.Error!void {
    self.anchor = 0;
    self.caret = @intCast(self.bytes.items.len);
    _ = try self.replace(text, .other);
    clear(self.allocator, &self.undo_steps);
    clear(self.allocator, &self.redo_steps);
}

/// The first and the last byte offset of the selection.
pub fn selection(self: *const Edit) [2]u32 {
    return .{ @min(self.caret, self.anchor), @max(self.caret, self.anchor) };
}

/// The selected bytes. Valid until the next change.
pub fn selected(self: *const Edit) []const u8 {
    const from, const to = self.selection();
    return self.bytes.items[from..to];
}

/// Puts the anchor at `from` and the caret at `to`, both on borders of characters.
pub fn select(self: *Edit, from: u32, to: u32) void {
    self.anchor = from;
    self.caret = to;
    self.last = .none;
}

/// In place of the selection. Line breaks and other control characters are left out, and what is too long is cut off.
/// False when nothing changed.
pub fn insert(self: *Edit, text: []const u8, is_typed: bool) Allocator.Error!bool {
    return self.replace(text, if (is_typed) .typing else .other);
}

/// Deletes the selection, or `unit` next to the caret.
pub fn delete(self: *Edit, direction: Direction, unit: Unit) Allocator.Error!bool {
    if (self.caret == self.anchor) self.caret = self.next(self.caret, direction, unit);
    if (self.caret == self.anchor) return false;
    // The anchor is where the caret was, which undo should give back.
    return self.replace("", .deleting);
}

/// With `extend`, the anchor stays. Without, a selection first shrinks to its side.
pub fn move(self: *Edit, direction: Direction, unit: Unit, extend: bool) void {
    const from, const to = self.selection();
    const place = if (!extend and from != to and unit == .character)
        (if (direction == .back) from else to)
    else
        self.next(self.caret, direction, unit);
    self.select(if (extend) self.anchor else place, place);
}

/// The word at byte `at`, as a double click does.
pub fn selectWord(self: *Edit, at: u32) void {
    const start = if (at < self.bytes.items.len) self.next(at, .forward, .character) else at;
    const from = self.next(start, .back, .word);
    self.select(from, self.next(from, .forward, .word));
}

/// Takes back the last step. False when there is none.
pub fn undo(self: *Edit) Allocator.Error!bool {
    return self.travel(&self.undo_steps, &self.redo_steps);
}

/// Does again what `undo` took back. False when there is nothing, as after a new edit.
pub fn redo(self: *Edit) Allocator.Error!bool {
    return self.travel(&self.redo_steps, &self.undo_steps);
}

fn travel(self: *Edit, from: *std.ArrayList(Snapshot), to: *std.ArrayList(Snapshot)) Allocator.Error!bool {
    if (from.items.len == 0) return false;
    try self.remember(to);
    const step = from.pop().?;
    self.bytes.deinit(self.allocator);
    self.bytes = .fromOwnedSlice(step.bytes);
    self.caret = step.caret;
    self.anchor = step.anchor;
    self.last = .none;
    return true;
}

fn replace(self: *Edit, text: []const u8, kind: Kind) Allocator.Error!bool {
    const from, const to = self.selection();
    var room = self.max_bytes -| (self.bytes.items.len - (to - from));
    var clean: std.ArrayList(u8) = .empty;
    defer clean.deinit(self.allocator);
    var characters = (std.unicode.Utf8View.init(text) catch return false).iterator();
    while (characters.nextCodepointSlice()) |character| {
        if (std.ascii.isControl(character[0])) continue;
        if (character.len > room) break;
        room -= character.len;
        try clean.appendSlice(self.allocator, character);
    }
    if (from == to and clean.items.len == 0) return false;

    // A space ends a step of typing, so that undo goes word by word.
    if (kind != self.last or kind == .other) try self.remember(&self.undo_steps);
    clear(self.allocator, &self.redo_steps);
    try self.bytes.replaceRange(self.allocator, from, to - from, clean.items);
    const place = from + @as(u32, @intCast(clean.items.len));
    self.select(place, place);
    self.last = if (std.mem.eql(u8, clean.items, " ")) .none else kind;
    return true;
}

fn remember(self: *Edit, steps: *std.ArrayList(Snapshot)) Allocator.Error!void {
    if (steps.items.len == max_steps) self.allocator.free(steps.orderedRemove(0).bytes);
    try steps.ensureUnusedCapacity(self.allocator, 1);
    steps.appendAssumeCapacity(.{ .bytes = try self.allocator.dupe(u8, self.bytes.items), .caret = self.caret, .anchor = self.anchor });
}

fn clear(allocator: Allocator, steps: *std.ArrayList(Snapshot)) void {
    for (steps.items) |step| allocator.free(step.bytes);
    steps.clearRetainingCapacity();
}

fn next(self: *const Edit, from: u32, direction: Direction, unit: Unit) u32 {
    const bytes = self.bytes.items;
    switch (unit) {
        .line => return if (direction == .back) 0 else @intCast(bytes.len),
        .character => {
            var at = from;
            if (direction == .back) {
                if (at > 0) at -= 1;
                while (at > 0 and isInside(bytes[at])) at -= 1;
            } else {
                if (at < bytes.len) at += 1;
                while (at < bytes.len and isInside(bytes[at])) at += 1;
            }
            return at;
        },
        .word => {
            // Over what separates words, then over one word.
            var at = from;
            if (direction == .back) {
                while (at > 0 and !isWord(bytes[at - 1])) at -= 1;
                while (at > 0 and isWord(bytes[at - 1])) at -= 1;
            } else {
                while (at < bytes.len and !isWord(bytes[at])) at += 1;
                while (at < bytes.len and isWord(bytes[at])) at += 1;
            }
            return at;
        },
    }
}

/// Every character outside ASCII counts as part of a word.
fn isWord(byte: u8) bool {
    return byte >= 0x80 or std.ascii.isAlphanumeric(byte) or byte == '_';
}

/// Not the first byte of a character.
fn isInside(byte: u8) bool {
    return byte & 0xC0 == 0x80;
}

test "typing, selecting and undoing" {
    var edit: Edit = .{ .allocator = std.testing.allocator };
    defer edit.deinit();
    for ([_][]const u8{ "o", "l", "á", " ", "m", "u" }) |key| try std.testing.expect(try edit.insert(key, true));
    try std.testing.expect(try edit.insert("ndo\n!", false));
    try std.testing.expectEqualStrings("olá mundo!", edit.bytes.items);

    edit.move(.back, .word, true);
    try std.testing.expectEqualStrings("mundo!", edit.selected());
    try std.testing.expect(try edit.delete(.back, .character));
    try std.testing.expect(try edit.delete(.back, .character));
    try std.testing.expect(try edit.delete(.back, .character));
    try std.testing.expectEqualStrings("ol", edit.bytes.items);

    // The deletions, the paste, the second word, the first.
    for ([_][]const u8{ "olá mundo!", "olá mu", "olá ", "" }) |expected| {
        try std.testing.expect(try edit.undo());
        try std.testing.expectEqualStrings(expected, edit.bytes.items);
    }
    try std.testing.expect(!try edit.undo());
    while (try edit.redo()) {}
    try std.testing.expectEqualStrings("ol", edit.bytes.items);
}

test "a full field cuts between characters" {
    var edit: Edit = .{ .allocator = std.testing.allocator, .max_bytes = 4 };
    defer edit.deinit();
    try edit.set("aéé");
    try std.testing.expectEqualStrings("aé", edit.bytes.items);
    edit.selectWord(0);
    try std.testing.expectEqualStrings("aé", edit.selected());
}
