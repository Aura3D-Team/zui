//! The functions of stb_truetype that `Font` calls, compiled from `c/stb_truetype.c`. Declared by hand: translating the
//! header would need the target's libc headers, which Zig cannot reach for Android.
/// `stbtt_fontinfo`, whose fields only stb reads. `c/stb_truetype.c` checks that it fits.
pub const FontInfo = extern struct { bytes: [256]u8 align(8) };

/// Zero on failure. The font keeps pointing into `data`.
pub extern fn stbtt_InitFont(info: *FontInfo, data: [*]const u8, offset: c_int) c_int;
/// The offset of font `index` of a file, or -1 when it is no font or has fewer.
pub extern fn stbtt_GetFontOffsetForIndex(data: [*]const u8, index: c_int) c_int;
pub extern fn stbtt_ScaleForPixelHeight(info: *const FontInfo, pixels: f32) f32;
pub extern fn stbtt_GetFontVMetrics(info: *const FontInfo, ascent: *c_int, descent: *c_int, line_gap: *c_int) void;
/// 0 when the font does not have the character.
pub extern fn stbtt_FindGlyphIndex(info: *const FontInfo, codepoint: c_int) c_int;
pub extern fn stbtt_GetGlyphHMetrics(info: *const FontInfo, glyph: c_int, advance: *c_int, left_bearing: *c_int) void;
pub extern fn stbtt_GetGlyphKernAdvance(info: *const FontInfo, left: c_int, right: c_int) c_int;
pub extern fn stbtt_GetGlyphBitmapBox(info: *const FontInfo, glyph: c_int, scale_x: f32, scale_y: f32, x0: *c_int, y0: *c_int, x1: *c_int, y1: *c_int) void;
pub extern fn stbtt_MakeGlyphBitmap(info: *const FontInfo, out: [*]u8, width: c_int, height: c_int, stride: c_int, scale_x: f32, scale_y: f32, glyph: c_int) void;
