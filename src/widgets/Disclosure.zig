//! A header that shows or hides its content. Also the base for tree nodes.
//!
//! - Property: `expanded: Property(bool)`.
//! - Animate the height with a clip. The content keeps its full size and is only revealed.
//! - `TreeView` later: the same header with an indent, plus the keyboard rules for trees.
//!
//! In Aura3D (C++ 0.13)
//! - `Disclosure`, `CollapsingHeader` and `TreeNode` in `engine/include/aura/UI/Widgets/Navigation.h`.
//!
//! Links
//! - Keyboard and roles: https://www.w3.org/WAI/ARIA/apg/patterns/disclosure/
//! - Trees: https://www.w3.org/WAI/ARIA/apg/patterns/treeview/
