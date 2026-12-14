//! The vocabulary of sizes: what a widget may ask for and what a parent may allow.
//!
//! Contents
//! - `Length`: a tagged union: `.auto` (as big as the content), `.px` (exact), `.percent` (of the parent), `.fill` (a weighted
//!   share of what is left).
//! - `Alignment`: start, center, end, stretch.
//! - `Spec`: width, height, min and max, margin, padding, alignment on both axes, and the grid cell.
//! - `Constraints`: min and max size that a parent passes down.
//!
//! The contract
//! - `measure(constraints) -> Size` goes first and may run several times. It must not depend on position.
//! - `arrange(rect)` goes second and runs once. It must not change a desired size.
//!
//! Watch out
//! - An infinite maximum is normal: a scroll view gives it to its child. `.fill` inside infinity has no answer, so treat it
//!   as `.auto`.
//! - A percentage of an `.auto` parent is also undefined. Choose a rule, write it here, and test it.
//!
//! In Aura3D (C++ 0.13)
//! - `engine/include/aura/UI/Layout/Layout.h`: `Length`, `LayoutSpec`, `Constraints`, `GridCell`.
//!
//! Tools
//! - std: `std.math.inf(f32)`.
//!
//! Links
//! - Constraints go down, sizes go up: https://docs.flutter.dev/ui/layout/constraints
