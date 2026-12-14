//! Which widget is under this point?
//!
//! Design
//! - Walk from the top: overlays first, then children from last to first, because the last one painted is on top.
//! - Stop at a widget whose clip does not contain the point. A hidden part of a scroll view must not react.
//! - Return the whole path from the root to the target. Events go to the target first, then to each parent until one handles it.
//! - Capture: after a press, the same widget receives all moves and the release, even outside its rectangle. Sliders and
//!   dragging need this.
//!
//! Watch out
//! - Run hover again after layout or scrolling, even when the pointer did not move.
//! - A finger is larger than a mouse tip. Extend small targets to about 24 logical pixels for touch.
//!
//! In Aura3D (C++ 0.13)
//! - Inside `UIRoot` in C++. The AuraUIDemo smoke test checks hit testing inside a scrolled list; scroll offsets are
//!   where hit testing usually goes wrong.
//!
//! Links
//! - Event order in browsers: https://www.w3.org/TR/uievents/#event-flow
//! - Pointer capture: https://www.w3.org/TR/pointerevents3/#pointer-capture
//! - Minimum target size: https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html
