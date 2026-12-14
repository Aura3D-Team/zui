//! Which widget receives the keyboard, and where Tab goes next.
//!
//! Design
//! - `focus(widget, reason)`: reason is pointer, keyboard or program. Show the focus ring only for the keyboard.
//! - `next()` and `previous()`: tree order, skipping what is hidden, disabled or not focusable.
//! - Scopes: a modal dialog keeps Tab inside. A radio group counts as one stop, and the arrow keys move within it.
//! - Moving focus also scrolls the widget into view.
//!
//! Watch out
//! - When the focused widget is removed or disabled, move focus to the nearest neighbour. Do not just lose it.
//!
//! In Aura3D (C++ 0.13)
//! - Inside `UIRoot` in C++; `tests/test_aui_input.cpp` covers Tab order.
//!
//! Links
//! - Keyboard interface rules: https://www.w3.org/WAI/ARIA/apg/practices/keyboard-interface/
//! - When to show the ring: https://www.w3.org/TR/selectors-4/#the-focus-visible-pseudo
