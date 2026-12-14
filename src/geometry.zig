//! Small value types: `Point`, `Size`, `Rect`, `Thickness` (padding, margin, border) and `Corners` (four radii).
//!
//! Functions: `contains`, `intersect`, `inset`, `outset`, `translate`, `isEmpty`, `snapToPixels(scale)`.
//!
//! Rules
//! - `f32` logical pixels, Y pointing down, rectangles as min + max. Intersection is then four min/max calls.
//! - `contains` includes the min edge and excludes the max edge. Two touching buttons never both claim the same pixel.
//! - Snap to device pixels only when drawing. Rounding during layout adds up and makes gaps.
//!
//! Good first file: no dependencies and easy to test.
//!
//! In Aura3D (C++ 0.13)
//! - `engine/include/aura/UI/Core/Geometry.h`: `Rect`, `Thickness`, `Corners`.
//!
//! Tools
//! - std: `std.math.clamp`, `std.math.lerp`, `std.testing.expectApproxEqAbs`.
