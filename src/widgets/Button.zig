//! Runs an action. Contains any child, usually a `Label`, sometimes an icon and a label.
//!
//! - Signal: `clicked`.
//! - Activates when the pointer is released inside, and with Enter or Space.
//! - Holding the pointer and leaving the rectangle cancels the click. People use this to change their mind.
//!
//! Write this second, after `Label`. It defines how every control handles hover, press, focus and disabled, so share that code.
//!
//! Links
//! - Keyboard and role: https://www.w3.org/WAI/ARIA/apg/patterns/button/
