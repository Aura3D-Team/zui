//! Re-exports `text/`: fonts, shaping, wrapping, glyph storage and editing.
//!
//! The pipeline: string -> `segment` (where may it break?) -> `Shaper` (which glyphs, where?) -> `Paragraph` (lines) ->
//! `GlyphCache` (pixels or curves) -> draw list.
//!
//! In Aura3D (C++ 0.13)
//! - `engine/include/aura/UI/Text/TextEngine.h` (`ITextShaper`, `AtlasTextShaper`, `TextStyle`) and `Text/Utf8.h`.
//!
//! Links
//! - The best overview of all the steps: https://raphlinus.github.io/text/2020/10/26/text-layout.html
