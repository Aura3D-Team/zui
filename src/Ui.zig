//! One interface: owns the widget tree, receives input, and produces a draw list. The app talks mostly to this type.
//!
//! zui is a retained toolkit. The tree is built once and then changed through properties and signals. Only what changed is
//! measured, recorded and drawn again, so an idle interface costs nothing.
//!
//! Holds: the allocator, the root widget, the overlay layer, focus, hover and pointer capture, running animations, the
//! theme, the shaper, the `Host`, and three dirty flags: layout, paint, hover.
//!
//! Frame flow
//! 1. `event(e)`: pointer, wheel, key and text events from the app.
//! 2. `update(delta_seconds)`: animations, then layout if it is dirty.
//! 3. `needsDraw()`: false means the app skips the frame and can sleep until the next event.
//! 4. `paint() -> *const draw.List`: records again only when something changed.
//!
//! Rules
//! - No window, no renderer, no clock. Time and events arrive as arguments, so tests can control all of them.
//! - One tree belongs to one thread.
//! - Sizes are logical pixels. The scale factor is applied once, when the draw list is turned into GPU data.
//!
//! In Aura3D (C++ 0.13)
//! - `engine/include/aura/UI/UIRoot.h`: owns the tree, routes input, keeps focus and the overlay layer. `UIView.h`
//!   connects it to a window and an `IRenderer`, with DPI scaling (`ViewScaling`).
//!
//! Tools
//! - std: `std.heap.ArenaAllocator` for data that lives one frame, reset with `.retain_capacity`.
//! - dvui (MIT, Zig 0.17): the most used Zig interface library. It is immediate mode, the other school. Worth reading for
//!   its backends and text handling. https://github.com/david-vanderson/dvui
//!
//! Links
//! - Retained and immediate mode compared: https://en.wikipedia.org/wiki/Retained_mode
