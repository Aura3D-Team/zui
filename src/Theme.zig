//! All the looks in one place: colors, sizes, text styles and the state rules.
//!
//! Contents
//! - `Palette`: names by role, not by color: `surface`, `text`, `accent`, `border`, `danger`.
//! - `Metrics`: font size, spacing, corner radius, control height, scroll bar width.
//! - `style(part, state) -> Style`: the final look of, for example, a button that is hovered.
//! - `light` and `dark`, ready to use.
//!
//! Design
//! - A theme is plain data, so it can be written in a `.zon` file and loaded at runtime or at comptime.
//! - A widget can override single fields. Optional fields that are null fall back to the theme.
//! - Interaction states are ordered: disabled, pressed, hovered, focused, normal. The first match wins.
//!
//! Watch out
//! - The focus ring must be visible in every theme. Keyboard users have nothing else.
//!
//! In Aura3D (C++ 0.13)
//! - `engine/include/aura/UI/Core/Theme.h`: `Palette`, `Metrics`, `Style`, `WidgetStyle`, `ScrollPhysics`.
//!
//! Tools
//! - std: `std.zon.parse` to load, `std.EnumArray(Part, Style)` to store.
//!
//! Links
//! - WCAG focus appearance: https://www.w3.org/WAI/WCAG22/Understanding/focus-appearance.html
//! - `std.zon` in the standard library: https://ziglang.org/documentation/0.17.0/std/#std.zon
