//! Turns raw pointer events into meaning: long press, drag and fling. Not written yet: `ScrollView` needs it first.
//! Clicks are done: `Control` tells a click from a press, and `Pointer` counts double clicks.
//!
//! Design
//! - A small state machine per pointer: idle -> pressed -> dragging or clicked.
//! - A drag starts after the pointer moved a few pixels (about 4 for a mouse, 8 for a finger). Before that it can still
//!   be a click.
//! - Velocity for a fling: use the last 100 milliseconds of movement, not only the last event.
//! - Who wins? A button inside a scroll view gives up its press when the drag threshold is passed, and it receives
//!   `cancelled`.
//!
//! Watch out
//! - Time comes from the event, never from a clock inside this file. Tests can then replay a recorded gesture.
//!
//! In Aura3D (C++ 0.13)
//! - Inside `UIRoot` and `ScrollView` in C++ (fling uses `ScrollPhysics`).
//!
//! Links
//! - Pointer Events: https://www.w3.org/TR/pointerevents3/
//! - Gesture arena, a good model for conflicts: https://docs.flutter.dev/ui/interactivity/gestures
