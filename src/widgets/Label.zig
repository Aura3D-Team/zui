//! Text that nobody edits. The first widget to write: it touches layout, text and drawing.
//!
//! - Properties: `text`, `size`, `color`, `wrap`, `alignment`, `max_lines` with an ellipsis.
//! - Keeps its `text.Paragraph` and rebuilds it only when the text, style or width changes.
//! - `measure` with wrapping depends on the width given by the parent: narrower means taller.
//!
//! In Aura3D (C++ 0.13)
//! - `Label` in `engine/include/aura/UI/Widgets/Basic.h`.
