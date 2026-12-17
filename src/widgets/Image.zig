//! Shows a texture from the app.
//!
//! - Properties: `texture: TextureId`, `source_size`, `fit` (contain, cover, fill, none), `tint`, `corner_radius`.
//! - The app loads and owns the texture. zui only passes the id on.
//! - Needs a text alternative for accessibility, or must be marked as decoration.
//!
//! In Aura3D (C++ 0.13)
//! - `Image` in `engine/include/aura/UI/Widgets/Basic.h`.
//!
//! Tools
//! - zigimg (MIT, pure Zig, declares 0.17) decodes PNG, JPEG and others, on the app's side.
//!   https://github.com/zigimg/zigimg
//!
//! Links
//! - The meaning of each fit mode: https://www.w3.org/TR/css-images-3/#the-object-fit
