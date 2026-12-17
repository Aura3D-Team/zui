//! Shows one choice and opens a list to pick another. Uses `Overlay.zig` and `VirtualList`.
//!
//! - Properties: `items`, `selected: Property(?usize)`, `placeholder`.
//! - The open list is at least as wide as the control and starts at the selected row.
//! - Typing letters selects the next match, also while it is closed.
//!
//! In Aura3D (C++ 0.13)
//! - `Dropdown` in `engine/include/aura/UI/Widgets/Menus.h`. The AuraUIDemo smoke test once failed because it expected
//!   a fixed number of entries after the backend list changed: tests should compare against the data, not a constant.
//!
//! Links
//! - Keyboard and roles: https://www.w3.org/WAI/ARIA/apg/patterns/combobox/
