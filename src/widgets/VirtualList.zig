//! A list with any number of rows that creates widgets only for the visible ones.
//!
//! - The app gives `count` and `bind(index, row)`. Rows that leave the view are reused for the ones that enter.
//! - Fixed row height first. `first = offset / height`, and everything is simple.
//! - Variable height later: keep measured heights and an estimate for the rest. Correct the offset when an estimate was wrong,
//!   so nothing jumps.
//!
//! Watch out
//! - State such as focus and selection belongs to the index, not to the row widget, because rows are reused.
//! - Tell accessibility the total count and each row's position.
//!
//! In Aura3D (C++ 0.13)
//! - Nothing in C++: AuraUIDemo builds every row of its list. This is new.
//!
//! Links
//! - Size and position of rows not loaded: https://www.w3.org/TR/wai-aria-1.2/#aria-setsize
