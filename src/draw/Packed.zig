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
//! Tools
//! - std: `@offsetOf` and `@sizeOf` in a comptime block.
//!
//! Links
//! - Instancing and shaders of a real editor: https://zed.dev/blog/videogame
//! - `extern struct`: https://ziglang.org/documentation/0.17.0/#extern-struct
