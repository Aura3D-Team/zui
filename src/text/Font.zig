//! One font file and its numbers, plus the list of fonts to try when a character is missing.
//!
//! Contents
//! - `Font`: the file's bytes, units per em, ascent, descent, line gap, and the map from character to glyph.
//! - `Family`: regular, bold, italic.
//! - `Fallback`: an ordered list. The first font that has the character wins.
//!
//! Design
//! - The caller passes the bytes. zui never searches the system for fonts; the app or framework does.
//! - Ship one good default font with `@embedFile`, so the first label works without any setup.
//!
//! Watch out
//! - Fonts are complex, untrusted files. The TrueType package below states that it does not support untrusted fonts.
//!   For files from users, use FreeType or HarfBuzz.
//! - Check the license before shipping a font. The SIL Open Font License allows embedding.
//!
//! In Aura3D (C++ 0.13)
//! - `FontAtlas` (`engine/include/aura/Core/AuraFont/`) loads the font and rasterizes glyphs.
//!
//! Tools
//! - TrueType by Andrew Kelley (pure Zig, declares 0.17): loading, kerning and bitmaps, with no C code. Best start.
//!   https://codeberg.org/andrewrk/TrueType
//! - freetype (Zig package by allyourcodebase): hinting, color fonts and every format.
//!   https://github.com/allyourcodebase/freetype
//!
//! Links
//! - OpenType specification: https://learn.microsoft.com/en-us/typography/opentype/spec/
//! - FreeType glyph metrics, with pictures: https://freetype.org/freetype2/docs/glyphs/glyphs-3.html
