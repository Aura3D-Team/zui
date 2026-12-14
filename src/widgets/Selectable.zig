//! One row that can be selected: the building block for lists, menus and dropdowns.
//!
//! - Properties: `selected`, plus an optional second text on the right. Signal: `activated`.
//! - It does not know its neighbours. The list that owns it handles arrow keys and multiple selection.
//!
//! In Aura3D (C++ 0.13)
//! - `Selectable` in `engine/include/aura/UI/Widgets/Controls.h`.
//!
//! Links
//! - Rows in a list: https://www.w3.org/WAI/ARIA/apg/patterns/listbox/
