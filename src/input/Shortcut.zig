//! Keys held together that run something: `ui.addShortcut(.parse("Ctrl+S"), &app, App.save)`.

const Shortcut = @This();

const std = @import("std");
const event = @import("../event.zig");

key: event.Key,
modifiers: event.Modifiers = .{},

/// What `Primary` stands for: the key that starts most shortcuts.
const primary: event.Modifiers = if (@import("builtin").os.tag.isDarwin()) .{ .super = true } else .{ .ctrl = true };

const names: std.StaticStringMap(event.Modifiers) = .initComptime(.{
    .{ "Ctrl", event.Modifiers{ .ctrl = true } },
    .{ "Shift", event.Modifiers{ .shift = true } },
    .{ "Alt", event.Modifiers{ .alt = true } },
    .{ "Super", event.Modifiers{ .super = true } },
    .{ "Primary", primary },
});

/// `"Ctrl+Shift+S"`, or `"Primary+S"` for Command on a Mac and Ctrl elsewhere. The key is a name from `event.Key` in
/// any case, or a digit.
pub fn parse(comptime text: []const u8) Shortcut {
    return comptime parsed: {
        @setEvalBranchQuota(10_000);
        const end = if (std.mem.findScalarLast(u8, text, '+')) |plus| plus + 1 else 0;
        var modifiers: u4 = 0;
        var parts = std.mem.tokenizeScalar(u8, text[0..end], '+');
        while (parts.next()) |part| {
            const held = names.get(part) orelse @compileError("no modifier is called " ++ part ++ ": " ++ text);
            modifiers |= @as(u4, @bitCast(held));
        }

        const name = text[end..];
        const is_digit = name.len == 1 and std.ascii.isDigit(name[0]);
        var buffer: [name.len]u8 = undefined;
        const lower = (if (is_digit) "digit_" else "") ++ std.ascii.lowerString(&buffer, name);
        const key = std.meta.stringToEnum(event.Key, lower) orelse
            @compileError("no key is called " ++ name ++ ": " ++ text);
        break :parsed .{ .key = key, .modifiers = @bitCast(modifiers) };
    };
}

/// Whether `press` is this key with exactly these modifiers.
pub fn matches(self: Shortcut, press: event.KeyPress) bool {
    return press.key == self.key and press.modifiers == self.modifiers;
}
