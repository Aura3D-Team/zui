//! From bytes to glyphs in place: `Font` knows the shapes, `Paragraph` puts them in lines, `GlyphCache` keeps their
//! pictures for the renderer, and `Edit` changes the bytes.

pub const Font = @import("text/Font.zig");
pub const GlyphCache = @import("text/GlyphCache.zig");
pub const Paragraph = @import("text/Paragraph.zig");
pub const Edit = @import("text/Edit.zig");
