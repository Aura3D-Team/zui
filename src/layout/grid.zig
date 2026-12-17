//! The algorithm behind `Grid`: rows and columns that line up.
//!
//! Steps
//! 1. Resolve `.px` and `.percent` tracks.
//! 2. `.auto` tracks take the largest child that sits in that track alone.
//! 3. Children that span several tracks add what is still missing, spread over the `.auto` ones.
//! 4. `.fill` tracks share the rest by weight.
//! 5. Do columns first, then measure the children again with their final width, then do rows. Text that wraps needs
//! this
//!    order.
//!
//! Design: pure functions on slices, like `flex.zig`.
//!
//! Watch out
//! - Handle spans from the smallest to the largest. The result is then the same for any child order.
//!
//! In Aura3D (C++ 0.13)
//! - `Grid` in `engine/include/aura/UI/Widgets/Layouts.h`.
//!
//! Links
//! - Track sizing algorithm: https://www.w3.org/TR/css-grid-2/#algo-track-sizing
