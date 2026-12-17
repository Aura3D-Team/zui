//! Stores glyphs in a form the GPU can draw. Two approaches, and the first is enough for a long time.
//!
//! 1. Atlas (start here)
//! - Draw each glyph once into a shared one-channel texture, with antialiasing. Remember where it is by (font, glyph,
//!   size, sub-pixel position).
//! - Pack with shelves: rows of similar height. Simple and good enough.
//! - Upload only the changed rectangle.
//! - When it is full, remove what was not used in this frame, or add a second page.
//!
//! 2. Curves on the GPU (Slug)
//! - The fragment shader computes coverage directly from the glyph's curves. Sharp at any size, rotation and zoom, with
//!   no texture. Good for large titles, zoomable canvases and text in a 3D world.
//! - Its patent was given to the public domain in March 2026. The reference shaders are MIT licensed, so keep the
//!   notice.
//! - HarfBuzz ships an implementation, `libharfbuzz-gpu`, which the project no longer calls experimental. Check that
//!   the Zig package builds it before planning on it.
//!
//! Watch out
//! - Small text needs sub-pixel positions (four horizontal steps are enough), or the letter spacing looks uneven.
//! - Keep one transparent pixel between glyphs, or neighbours bleed in.
//! - Glyphs are coverage, not color. The texture format is `r8_unorm`, never sRGB.
//! - Avoid LCD sub-pixel rendering. It fails on rotated screens, OLED panels and transparent layers.
//!
//! In Aura3D (C++ 0.13)
//! - `FontAtlas` pages are `Coverage8` textures (one byte a texel), uploaded when a new glyph lands
//!   (`DrawListRenderer::_syncPages`). Upload only the changed rectangle.
//!
//! Tools
//! - TrueType: `glyphBitmap` gives the pixels. FreeType gives better small text, through hinting.
//! - std: `std.AutoHashMapUnmanaged(Key, Slot)`.
//!
//! Links
//! - Slug, ten years later: https://terathon.com/blog/decade-slug.html
//! - Reference shaders: https://github.com/EricLengyel/Slug
//! - HarfBuzz GPU library: https://harfbuzz.github.io/harfbuzz-hb-gpu.html
//! - Texture packing, used by Firefox: https://github.com/nical/guillotiere
