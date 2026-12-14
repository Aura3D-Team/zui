//! Several pages in the same place, with a row of tabs.
//!
//! - Property: `current: Property(usize)`.
//! - The tab row is one Tab stop. Arrow keys change the tab.
//! - Build a page when it is first shown, and keep it afterwards so its state survives.
//!
//! In Aura3D (C++ 0.13)
//! - `TabView` in `engine/include/aura/UI/Widgets/Navigation.h`.
//!
//! Links
//! - Keyboard and roles: https://www.w3.org/WAI/ARIA/apg/patterns/tabs/
