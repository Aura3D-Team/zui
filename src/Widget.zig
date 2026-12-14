//! The base every widget shares: its place in the tree, its layout, its state, and its behavior table.
//!
//! Fields: parent, first child, next sibling, `layout.Spec`, final rectangle, flags (visible, enabled, focusable, dirty),
//! optional style override, optional name, and a `*const VTable`.
//!
//! VTable
//! - `measure(self, constraints) -> Size`: how big would you like to be?
//! - `arrange(self, rect)`: this is what you get. Place your children.
//! - `paint(self, *draw.List)`
//! - `event(self, Event) -> bool`: true when handled.
//! - `accessibility(self) -> accessibility.Info`
//! - `deinit(self, allocator)`
//!
//! How a concrete widget works in Zig
//! - It contains a `widget: Widget` field. From a `*Widget`, the table's functions get the outer type back with
//!   `@fieldParentPtr("widget", self)`.
//! - Zig has no inheritance. This embedding plus a table is the normal replacement, and the standard library does it too.
//!
//! Rules
//! - The parent owns its children. Widgets never move in memory, so a pointer stays valid until the widget is removed.
//! - Removing a widget also clears its focus, hover, capture and running animations. Forgetting one leaves a dangling
//!   pointer, the most common crash in this kind of toolkit.
//!
//! In Aura3D (C++ 0.13)
//! - `engine/include/aura/UI/Widget.h`: virtual `measure`, `arrange`, `paint` and event handlers; `WidgetRef` is a weak
//!   reference that clears when the widget is removed. The lifecycle tests (`tests/test_aui_lifecycle.cpp`) are worth
//!   porting first: removal during a signal is where retained UIs crash.
//!
//! Tools
//! - std: `std.DoublyLinkedList` shows the embedded-node pattern with `@fieldParentPtr`.
//! - std: `std.heap.MemoryPool` when one widget type is created in the thousands.
//!
//! Links
//! - `@fieldParentPtr`: https://ziglang.org/documentation/0.17.0/#fieldParentPtr
