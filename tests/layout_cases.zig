//! Layout tests: a table of cases, with inputs and expected rectangles.
//!
//! - One small struct per case: container size, children, expected result. Adding a case is one line.
//! - Include the strange ones: zero size, infinite space, min larger than max, no children, only `.fill` children.
//! - Compare with a browser when in doubt: write the same flexbox in HTML and read the sizes.
//!
//! In Aura3D (C++ 0.13)
//! - `tests/test_aui_layout.cpp`.
//!
//! Tools
//! - std: `std.testing.expectApproxEqAbs`. `std.testing.fuzz`: random trees must never place a child outside its parent
//!   unless it overflows on purpose.
