//! Describes the interface to screen readers. Plain data here, with the system bridge behind it.
//!
//! Design
//! - `Role`: button, checkbox, slider, text field, list, tab, and so on.
//! - `Info`: role, label, value, state (checked, expanded, disabled), and the actions it supports.
//! - `snapshot(ui) -> Tree`: a flat list of nodes with ids, rectangles and children.
//! - Every widget fills in its `Info` from the first version. Adding this at the end means touching every widget again.
//!
//! Bridge, later and optional: AccessKit takes such a tree and talks to the systems of Windows, macOS and Linux.
//!
//! Watch out
//! - Ids must stay the same between frames, or the screen reader loses its place.
//! - An icon button has no text. Require a label, at least with a log warning in debug builds.
//!
//! In Aura3D (C++ 0.13)
//! - `engine/include/aura/UI/Core/Accessibility.h`: `AccessibilityNode` per widget, plain data; its header says nothing
//!   talks to AT-SPI, UI Automation or NSAccessibility yet.
//!
//! Tools
//! - accesskit-c: C bindings with prebuilt libraries. Translate the header in build.zig.
//!   https://github.com/AccessKit/accesskit-c
//! - zaccesskit: a Zig 0.17 port, experimental and with incomplete platform support.
//!   https://github.com/CoffeeImpliesCode/zaccesskit
//!
//! Links
//! - AccessKit: https://accesskit.dev
//! - Roles and states: https://www.w3.org/TR/wai-aria-1.2/#role_definitions
//! - Patterns per widget: https://www.w3.org/WAI/ARIA/apg/patterns/
