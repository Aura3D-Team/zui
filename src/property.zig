//! `pub fn Property(comptime T: type) type`: a value that tells others when it changes. `slider.value` is a
//! `Property(f32)`.
//!
//! Design
//! - `get()`, `set(value)`, `changed: Signal(T)`.
//! - `set` with an equal value does nothing. Code that writes the same number every frame wakes nobody.
//! - `bind(other)` follows another property of the same type. `bindWith(other, convert)` converts on the way, for example a
//!   number to a label's text.
//!
//! Watch out
//! - Two properties bound to each other do not loop, because the second `set` sees an equal value. Keep it that way:
//!   compare before emitting. Floats with rounding can break this, so test it.
//! - For strings, the property owns a copy. Say so in the doc comment.
//!
//! In Aura3D (C++ 0.13)
//! - `engine/include/aura/UI/Core/Property.h`: `Property<T>` with `bindFrom(source, transform)`, which returns a
//!   `ScopedConnection`. The binding ends when either side does.
//!
//! Tools
//! - std: `std.meta.eql` compares most types. Slices need `std.mem.eql`.
