//! The layer above everything: menus, dropdown lists, tooltips and dialogs.
//!
//! One problem, solved once: place something next to an anchor, draw it on top, give it input first, and close it on a
//! click elsewhere. Every popup widget uses this file.
//!
//! Design
//! - `open(widget, .{ .anchor = rect, .placement = .below, .modal = false }) -> Id` and `close(id)`.
//! - Placement: try the requested side, flip when it does not fit, then shift to stay inside the window.
//! - A stack: a submenu belongs to its menu, and closing the parent closes the children.
//! - Modal: dims what is below and keeps focus inside. Focus goes back to its previous owner on close.
//!
//! Watch out
//! - Escape closes the top entry only.
//! - The anchor can move or disappear while the popup is open. Update the position, or close it.
//!
//! In Aura3D (C++ 0.13)
//! - `engine/include/aura/UI/Overlay.h`: `OverlayLayer` with `OverlayDesc` and `OverlayTransition`.
//!   `tests/test_aui_overlay.cpp` covers opening, dismissing on outside clicks, and stacking.
//!
//! Links
//! - Dialog keyboard rules: https://www.w3.org/WAI/ARIA/apg/patterns/dialog-modal/
//! - Placement, flipping and shifting explained: https://floating-ui.com/docs/getting-started
