//! Title bar and buttons, for windows that draw their own frame.
//!
//! - zui draws and reports. The app performs the actions, so this widget has signals: `minimize`, `maximize`, `close`, `drag_begin`,
//!   `resize_begin(edge)`.
//! - Needed on Wayland desktops that give no decoration, such as GNOME, and for apps with a custom look.
//!
//! Watch out
//! - The system must do the moving and resizing, or snapping and tiling break. The app forwards the signals to it.
//! - Follow the desktop's button order and side.
//!
//! Links
//! - Wayland move and resize: https://wayland.app/protocols/xdg-shell
//! - Wayland decoration negotiation: https://wayland.app/protocols/xdg-decoration-unstable-v1
