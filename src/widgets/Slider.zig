//! Picks a number by dragging.
//!
//! - Properties: `value: Property(f32)`, `min`, `max`, `step`.
//! - Captures the pointer while dragging, so it may leave the rectangle.
//! - Keys: arrows for one step, Page Up and Page Down for ten, Home and End for the limits.
//! - Compute the value from the pointer's position, not by adding deltas. Adding drifts.
//!
//! Links
//! - Keyboard and role: https://www.w3.org/WAI/ARIA/apg/patterns/slider/
