//! Turns a string into positioned glyphs. An interface with two implementations.
//!
//! Interface: `shape(text, font, size, direction, script) -> []Glyph`, where a glyph has an id, an advance, an offset
//! and a `cluster`: the byte where it came from. Carets and selections depend on `cluster`.
//!
//! Implementations
//! 1. `Simple`: one character, one glyph, plus kerning. Correct for English and most European languages.
//! 2. `HarfBuzz`: ligatures, accents, Arabic, Devanagari, emoji sequences. What browsers use.
//!
//! Before shaping, split the text into runs with the same font, script and direction.
//!
//! Watch out
//! - One character is not one glyph. Never compute positions by counting characters.
//! - Shaping is slow. Cache results by (text, font, size) and shape again only when the text changes.
//!
//! In Aura3D (C++ 0.13)
//! - `ITextShaper` with one implementation, `AtlasTextShaper`: no complex shaping. The interface is what lets the UI
//!   tests run with a fixed fake shaper.
//!
//! Tools
//! - harfbuzz (Zig package by allyourcodebase). https://github.com/allyourcodebase/harfbuzz
//! - zg has a `Scripts` module for splitting runs.
//!
//! Links
//! - HarfBuzz manual: https://harfbuzz.github.io/
//! - What shaping is: https://harfbuzz.github.io/what-is-harfbuzz.html
//! - Unicode scripts: https://www.unicode.org/reports/tr24/
