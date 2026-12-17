//! A list of actions: menu bar, context menu and submenus. Uses `Overlay.zig`.
//!
//! - Items have a text, an optional shortcut text, an optional check mark and a signal.
//! - Keys: arrows, Enter, Escape, Left and Right for submenus, and a typed letter that jumps to the next match.
//! - A submenu opens after a short delay. Moving diagonally towards it must not close it: keep it open while the
//!   pointer moves inside the triangle towards the submenu.
//!
//! In Aura3D (C++ 0.13)
//! - `Menu` in `engine/include/aura/UI/Widgets/Menus.h`.
//!
//! Links
//! - Keyboard and roles: https://www.w3.org/WAI/ARIA/apg/patterns/menubar/
