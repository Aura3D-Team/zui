//! Shaped text broken into lines, and the map between bytes and pixels.
//!
//! Contents
//! - `glyphs`, and `lines` with their byte range, width, top and baseline.
//! - `size`: the widest line by the total height.
//! - `init(shaper, text, style, max_width)`.
//!
//! Questions it answers
//! - `hitTest(point) -> byte`: where did the user click?
//! - `caret(byte, affinity) -> Rect`: where is the caret? `affinity` chooses between the end of one line and the start of the
//!   next, which are the same byte.
//! - `selectionRects(from, to)`: what to highlight.
//!
//! Design
//! - Shape once per paragraph, then break lines using the advances. Shape again only around a break.
//! - Labels keep their `Paragraph` and rebuild it only when the text, style or width changes.
//! - Options: no wrap, wrap at words, wrap anywhere, and an ellipsis for overflow.
//!
//! Watch out
//! - Spaces at a line end do not count for its width, but the caret can still stand on them.
//!
//! In Aura3D (C++ 0.13)
//! - `ShapedText` and `ShapedLine` in `engine/include/aura/UI/Text/TextEngine.h`.
//!
//! Links
//! - CSS Text, the rules for wrapping and alignment: https://www.w3.org/TR/css-text-3/
