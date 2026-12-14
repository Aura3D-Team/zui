//! `Row` and `Column`: children next to each other or below each other. Also the general panel with a background.
//!
//! - Properties: `axis`, `gap`, `alignment`, `distribution`. The numbers come from `layout/flex.zig`.
//! - Draws its background, border and shadow only when the style has them.
//! - `row(...)` and `column(...)` are two small functions that set `axis`.
//! - A `Spacer` is an empty box with `.fill`. It does not need its own type.
//!
//! In Aura3D (C++ 0.13)
//! - `Box`, `Row`, `Column`, `Spacer` in `engine/include/aura/UI/Widgets/Layouts.h`.
