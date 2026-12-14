//! Shows how much of a task is done.
//!
//! - Property: `value: Property(?f32)` from 0 to 1. `null` means "working, length unknown" and plays an animation.
//! - The unknown state keeps the interface awake. Stop it when it is not visible.
//!
//! In Aura3D (C++ 0.13)
//! - `ProgressBar` in `engine/include/aura/UI/Widgets/Controls.h`.
//!
//! Links
//! - Role and values: https://www.w3.org/WAI/ARIA/apg/patterns/meter/
