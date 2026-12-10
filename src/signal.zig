//! `pub fn Signal(comptime Args: type) type`: one sender, many listeners. `button.clicked` is a `Signal(void)`.
//!
//! Design
//! - `connect(context, callback) -> Connection`, `disconnect(connection)`, `emit(args)`.
//! - Zig has no closures. A listener is a function pointer plus a typed context pointer:
//!   `fn (app: *App, value: f32) void`.
//! - A connection is an id, not a pointer. Disconnecting twice does nothing.
//!
//! Watch out
//! - A listener may connect, disconnect or delete the sender while `emit` runs. Walk by index, mark removed entries, and
//!   clean up after the outermost `emit`. Write a test for each of these cases first.
//! - The context must outlive the connection. Disconnect in the owner's `deinit`.
//!
//! Tools
//! - std: `std.ArrayList` with `swapRemove` for the cleanup step.
