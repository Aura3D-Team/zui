//! Scratch executable (`zig build run`): builds a small interface and prints its draw list. No window, no GPU.
//!
//! Good contents, in order
//! 1. A column with a label and a button. Print each widget's rectangle.
//! 2. Feed it fake pointer events and print the button's `clicked` signal.
//! 3. Print the draw list as text. The golden tests use the same output.
//!
//! In Aura3D (C++ 0.13)
//! - `apps/AuraUIDemo` is the C++ gallery, with `--smoke-test` driving every widget headlessly (41 checks). A smoke
//!   mode like that, run in CI, catches what unit tests miss.
