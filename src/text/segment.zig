//! Where text may be cut: between visible characters, between words, and at line ends.
//!
//! Functions
//! - `graphemes(text)`: what a person calls one character. The caret and Backspace move by these.
//! - `words(text)`: for double click and Ctrl+Arrow.
//! - `lineBreaks(text)`: allowed and required breaks, for wrapping.
//! - `bidi(text)`: direction runs, for Arabic and Hebrew mixed with Latin.
//!
//! Order of work: graphemes first (text editing needs them), then line breaks, then words, then bidi.
//!
//! Watch out
//! - A flag emoji is two code points and eight bytes. A family emoji can be seven code points. Splitting at code points
//!   breaks both.
//! - "Break at spaces" is wrong for Chinese, Japanese and Thai.
//!
//! In Aura3D (C++ 0.13)
//! - `engine/include/aura/UI/Text/Utf8.h`: code points only.
//!
//! Tools
//! - std: `std.unicode.Utf8View` to decode, `std.unicode.utf8ValidateSlice` at the border.
//! - uucode (MIT, Zig 0.17): graphemes, and Unicode tables chosen at build time.
//!   https://github.com/jacobsandlund/uucode
//! - zg (MIT, Zig 0.17.1): graphemes, words, scripts and normalization. https://codeberg.org/atman/zg
//! - Neither README lists line breaking or bidi. For those: libunibreak (zlib, C)
//!   https://github.com/adah1972/libunibreak and SheenBidi (Apache-2.0, C) https://github.com/Tehreer/SheenBidi
//!
//! Links
//! - Graphemes and words: https://www.unicode.org/reports/tr29/
//! - Line breaking: https://www.unicode.org/reports/tr14/
//! - Bidirectional text: https://www.unicode.org/reports/tr9/
//! - Official test files: https://www.unicode.org/Public/UCD/latest/ucd/auxiliary/
