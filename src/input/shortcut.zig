//! Keyboard shortcuts: parse, compare, show and dispatch them.
//!
//! Design
//! - `Shortcut`: logical key + modifiers. `parse("Ctrl+Shift+S")` works at comptime, so a typo is a compile error.
//! - `primary` modifier: Command on macOS, Ctrl elsewhere.
//! - `format(writer)`: the text a menu shows next to the item.
//! - Dispatch order: the focused widget, its parents, then the window. Text fields keep Ctrl+C for themselves.
//!
//! Watch out
//! - On many European keyboards, AltGr arrives as Ctrl+Alt. Do not treat it as a shortcut when the event also produced text.
//!
//! In Aura3D (C++ 0.13)
//! - `Shortcut` in `engine/include/aura/UI/Core/Event.h`.
//!
//! Tools
//! - std: `std.StaticStringMap(Key)` for the names, `std.mem.splitScalar` for the parts.
//!
//! Links
//! - Key names and values: https://www.w3.org/TR/uievents-key/
