//! The draw list turned into data the GPU reads directly: one array of small, equal structs.
//!
//! Design
//! - `Instance`, an `extern struct`: rectangle, clip rectangle, UV rectangle, fill color, border color, four radii, border
//!   width, texture id, kind (`solid`, `glyph`, `image`, `shadow`). Aim for 96 bytes or less: pack colors as four `u8` and radii as
//!   `f16`.
//! - `build(list, scale)`: the only place where logical pixels become device pixels.
//! - A text command becomes one instance per glyph.
//! - Also output `batches`: ranges with the same texture, for renderers without a texture heap.
//!
//! Watch out
//! - This struct is a contract with a shader in another repository. Check its size at comptime, and write the offsets in a
//!   comment when it is stable.
//! - Keep the order. Transparent things must be drawn back to front, so do not sort by texture.
//!
//! In Aura3D (C++ 0.13)
//! - Aura3D 0.13 packs into `gfx::Quad` (24 bytes: f32 position, f16 size, sRGB8 colour, four u16 UVs) and draws with
//!   `drawQuads`, one call per texture run, against 168 bytes a quad through `drawBatch`. Clipping is done on the CPU
//!   by shrinking the quad and its UVs.
//! - f16 sizes are exact only up to 2048, so a quad larger than 2048 device pixels goes out as two (`kMaxExactSize` in
//!   `engine/src/UI/Backend/DrawListRenderer.cpp`).
//! - The UI builds its quads into its own vector and `drawQuads` copies them, because the retained tree is reused
//!   across frames. A one-shot UI could write straight into `allocateQuads` and skip the copy.
//!
//! Tools
//! - std: `@offsetOf` and `@sizeOf` in a comptime block.
//!
//! Links
//! - Instancing and shaders of a real editor: https://zed.dev/blog/videogame
//! - `extern struct`: https://ziglang.org/documentation/0.17.0/#extern-struct
