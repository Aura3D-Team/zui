//! Behavior tests: send events, then check signals and state. No window needed.
//!
//! - Click a button. Press, leave and release: no click.
//! - Tab through a form, forward and backward.
//! - Type, select, cut, undo.
//! - Remove a widget inside its own `clicked` callback. This is the classic crash.
//! - Open a menu, press Escape, and check that focus went back.
//!
//! Tools
//! - std: `std.testing.allocator` also proves that removed widgets are freed.
