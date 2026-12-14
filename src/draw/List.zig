//! What widgets paint into: a list of simple commands in paint order. No GPU types, so tests can compare it.
//!
//! Commands, as a tagged union
//! - `rect`: fill, border color and width, corner radii.
//! - `shadow`: rectangle, radii, blur, offset, color.
//! - `text`: a pointer to shaped text, a position and a color.
//! - `image`: a texture id, UV rectangle, tint and radii.
//!
//! Design
//! - Each command stores the clip rectangle that was active. There are no "set clip" commands, so the order of state changes
//!   can never be wrong.
//! - `pushClip` / `popClip` and `pushOpacity` / `popOpacity` nest. In Zig, pair them with `defer`.
//! - Skip a command whose rectangle is outside its clip. Long scrolled lists then cost almost nothing.
//! - Keep the capacity between frames. A steady interface allocates nothing.
//!
//! Watch out
//! - Shaped text is borrowed. Its owner must keep it alive until the list is cleared.
//! - Opacity on a group of overlapping shapes is not the same as opacity on each one. Start with "each one" and document it.
//!
//! In Aura3D (C++ 0.13)
//! - `engine/include/aura/UI/Core/DrawList.h`: `DrawCommand`s with `ClipScope` and `EffectScope`; `ShapedText` for text
//!   runs.
//!
//! Tools
//! - std: `std.ArrayList(Command)` with `clearRetainingCapacity`. `std.testing.expectEqualDeep` in tests.
