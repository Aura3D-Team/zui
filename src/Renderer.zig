//! The interface zui needs from a renderer. The app implements it. zui never draws anything itself.
//!
//! Functions, as a pointer + table struct in the style of `std.mem.Allocator`
//! - `createTexture(size, format) -> TextureId`, `updateTexture(id, rect, pixels)`, `destroyTexture(id)`: for glyph pages
//!   and images.
//! - `draw(*const draw.Packed, viewport, scale)`: one call per frame with all instances.
//!
//! Design
//! - `TextureId` is `enum(u32) { none = 0, _ }`. zui does not know what is behind it. With zender's modern tier, it is the
//!   index in the texture heap.
//! - A table of function pointers is fine here: it is called a few times per frame, not once per rectangle.
//!
//! Who implements it
//! - The Aura3D framework, with a module that draws through zender.
//! - Tests, with a version that only counts calls.
//!
//! How the GPU side should work (it lives in the framework, and these notes are the contract)
//! - One pipeline and one instanced draw. Each instance is a rectangle with a kind. The vertex shader makes the four corners
//!   from the vertex index, with no vertex buffer.
//! - Rounded corners, borders and shadows are computed in the fragment shader from a distance function. They stay sharp at
//!   every size and scale.
//! - Modern tier: instances are read through a GPU pointer, and each carries its texture index. One draw for everything.
//! - Portable tier: split the list where the texture changes.
//! - Output premultiplied alpha, with blend factors `one, one_minus_src_alpha`.
//!
//! In Aura3D (C++ 0.13)
//! - `engine/include/aura/UI/Backend/DrawListRenderer.h` talks to `IRenderer` directly: `drawQuads` per texture run.
//!   Keeping that behind an interface here is what makes zui testable without zender (`tests/StubRenderer.h` plays this
//!   role in C++).
//!
//! Links
//! - Interfaces in Zig, the allocator as example: https://ziglang.org/documentation/0.17.0/#Implementing-an-Allocator
//! - A full GPU interface with this design: https://zed.dev/blog/videogame
//! - Distance functions: https://iquilezles.org/articles/distfunctions2d/
//! - Rounded shadows in one pass: https://madebyevan.com/shaders/fast-rounded-rectangle-shadows/
