//! Re-exports `text/`: fonts, shaping, wrapping, glyph storage and editing.
//!
//! The pipeline: string -> `segment` (where may it break?) -> `Shaper` (which glyphs, where?) -> `Paragraph` (lines) ->
//! `GlyphCache` (pixels or curves) -> draw list.
//!
//! Links
//! - The best overview of all the steps: https://raphlinus.github.io/text/2020/10/26/text-layout.html
