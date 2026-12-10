//! A short explanation next to the pointer or the focused widget. Uses `Overlay.zig`.
//!
//! - Opens after a delay of about half a second, and immediately when another tooltip was visible a moment ago.
//! - Also opens on keyboard focus. Escape closes it.
//! - It never takes focus and never blocks the pointer. Important information does not belong in it.
//!
//! Links
//! - Behavior: https://www.w3.org/WAI/ARIA/apg/patterns/tooltip/
