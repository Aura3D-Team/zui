//! Shows a part of something larger.
//!
//! - The child is measured with infinite space on the axes that scroll.
//! - Wheel, touchpad, dragging the bar, finger drag with a fling, and the keyboard.
//! - `scrollIntoView(widget)`, which focus and text fields use.
//! - Scrolling changes an offset and repaints. It must not run layout again.
//!
//! Watch out
//! - With nested scroll views, the inner one scrolls first and passes the rest on when it reaches its end.
//! - A touchpad already sends smooth pixel steps. Add smoothing only to a wheel that sends lines.
//!
//! In Aura3D (C++ 0.13)
//! - `ScrollView` in `engine/include/aura/UI/Widgets/Layouts.h`.
//!
//! Links
//! - Passing scroll on: https://www.w3.org/TR/css-overscroll-1/
