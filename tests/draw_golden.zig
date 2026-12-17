//! Golden tests: build an interface, print its draw list as text, and compare with a saved file.
//!
//! - Text files can be read in a code review. A changed pixel hash cannot.
//! - An option such as `-Dupdate-golden` writes the new files after a wanted change.
//! - Print numbers with two decimals, so small float differences between machines do not fail the test.
//!
//! Later, for real pixels: a small CPU renderer that draws the list into an image.
//!
//! In Aura3D (C++ 0.13)
//! - `tests/test_aui_paint.cpp` and `tests/test_aui_raster.cpp`: painting into `tests/StubRenderer.h` and comparing
//!   pixels. A text form of the draw list, as planned here, makes failures readable in a diff.
//!
//! Tools
//! - std: `std.testing.expectEqualStrings` shows the difference, `@embedFile` loads the saved text.
//! - z2d (MPL-2.0, pure Zig, declares 0.17): a 2D rasterizer for the pixel version. As a test-only dependency, its
//!   license does not affect zui. https://github.com/vancluever/z2d
