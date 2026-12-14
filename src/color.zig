//! Colors: the type, the conversions, and blending between two of them.
//!
//! Design
//! - `Color`: four `f32`, linear light, premultiplied alpha. This is the form used for blending.
//! - `fromHex("#1e90ff")` and `fromSrgb8(r, g, b, a)` convert on the way in, because people write colors in sRGB.
//! - `mix(a, b, t)` works in Oklab, so gradients and hover animations stay even and do not turn grey in the middle.
//! - `contrast(a, b)` returns the WCAG ratio. A theme test can then require at least 4.5 for text.
//!
//! Watch out
//! - sRGB values blended as if they were linear give dark edges on rounded corners and thin text. Convert once at the
//!   border and render to an `_SRGB` target.
//! - Premultiply after converting to linear, not before.
//!
//! In Aura3D (C++ 0.13)
//! - Aura3D packs colours once per draw command with `gfx::packColor` (`engine/include/aura/Core/Quad.h`): sRGB 8 bits
//!   for RGB, linear alpha. Blend in linear space and pack at the end, or gradients band.
//!
//! Tools
//! - std: `std.fmt.parseInt` for hex digits. Make `fromHex` work at comptime, so a wrong literal is a compile error.
//!
//! Links
//! - Oklab: https://bottosson.github.io/posts/oklab/
//! - CSS Color 4, exact conversions: https://www.w3.org/TR/css-color-4/
//! - Contrast ratio: https://www.w3.org/TR/WCAG22/#dfn-contrast-ratio
