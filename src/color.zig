//! `Color`, and the way in from the sRGB values people write.

const std = @import("std");

/// Linear light, multiplied by alpha: the form that blends and mixes correctly. Make one with `linear` or `hex`.
pub const Color = struct {
    r: f32 = 0,
    g: f32 = 0,
    b: f32 = 0,
    a: f32 = 0,

    /// Nothing to see.
    pub const transparent: Color = .{};

    /// From linear values that are not yet multiplied by `a`.
    pub fn linear(r: f32, g: f32, b: f32, a: f32) Color {
        return .{ .r = r * a, .g = g * a, .b = b * a, .a = a };
    }

    /// `"#1e90ff"`, or `"#1e90ff80"` with alpha.
    pub fn hex(comptime text: []const u8) Color {
        return comptime parsed: {
            if ((text.len != 7 and text.len != 9) or text[0] != '#')
                @compileError("a color looks like \"#1e90ff\" or \"#1e90ff80\", not \"" ++ text ++ "\"");
            const digits = std.fmt.parseInt(u32, text[1..], 16) catch @compileError("not a hex number: " ++ text);
            const rgba: [4]u8 = @bitCast(std.mem.nativeToBig(u32, if (text.len == 7) digits << 8 | 0xff else digits));
            break :parsed srgb8(rgba[0], rgba[1], rgba[2], rgba[3]);
        };
    }

    /// From the bytes of an image or a color picker.
    pub fn srgb8(r: u8, g: u8, b: u8, a: u8) Color {
        return .linear(decode(r), decode(g), decode(b), unit(a));
    }

    /// The same color, with `opacity` times the alpha.
    pub fn fade(color: Color, opacity: f32) Color {
        return .{ .r = color.r * opacity, .g = color.g * opacity, .b = color.b * opacity, .a = color.a * opacity };
    }

    /// From `a` at 0 to `b` at 1.
    pub fn mix(a: Color, b: Color, t: f32) Color {
        return .{
            .r = std.math.lerp(a.r, b.r, t),
            .g = std.math.lerp(a.g, b.g, t),
            .b = std.math.lerp(a.b, b.b, t),
            .a = std.math.lerp(a.a, b.a, t),
        };
    }

    fn unit(byte: u8) f32 {
        return @as(f32, @floatFromInt(byte)) / 255;
    }

    /// https://registry.khronos.org/DataFormat/specs/1.3/dataformat.1.3.html#TRANSFER_SRGB
    fn decode(byte: u8) f32 {
        const encoded = unit(byte);
        return if (encoded <= 0.04045) encoded / 12.92 else std.math.pow(f32, (encoded + 0.055) / 1.055, 2.4);
    }
};
