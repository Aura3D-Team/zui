//! What a screen reader says a widget is. Each widget sets `Widget.role` and `Widget.name` from its first version on.
//!
//! The bridge to the system comes later: https://accesskit.dev

/// https://www.w3.org/TR/wai-aria-1.2/#role_definitions
pub const Role = enum {
    none,
    group,
    text,
    image,
    button,
    checkbox,
    radio,
    slider,
    progress_bar,
    text_field,
    dropdown,
    menu,
    list_item,
    tab,
    scroll_view,
};
