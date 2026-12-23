//! What the app sends in: `Event`. It belongs to no window library. GLFW, SDL or anything else works by turning its own
//! events into these.

const Point = @import("geometry.zig").Point;

/// Positions are pixels of the surface, the same ones `Ui.resize` counts in.
pub const Event = union(enum) {
    pointer_move: Pointer,
    pointer_down: Pointer,
    pointer_up: Pointer,
    /// The system took the finger or pen away in the middle of something. Nothing is clicked.
    pointer_cancel: Pointer,
    /// The mouse left the window.
    pointer_leave,
    wheel: Wheel,
    key_down: KeyPress,
    key_up: KeyPress,
    /// Typed text, UTF-8, the way the system composed it. Never build it from keys.
    text: []const u8,
    /// Another window has the keyboard now.
    focus_lost,
};

/// The mouse, a finger or a pen at one moment.
pub const Pointer = struct {
    position: Point,
    /// When it happened, on any clock that never goes back. Double clicks are measured with it.
    time_ns: u64,
    kind: Kind = .mouse,
    /// Which finger. The first one down moves the interface, and the others are left to the app.
    id: u64 = 0,
    /// For `pointer_down` and `pointer_up`.
    button: Button = .left,
    modifiers: Modifiers = .{},
    /// 2 for the second press of a double click. zui counts it, so leave it alone.
    click_count: u32 = 1,

    pub const Kind = enum { mouse, touch, pen };
    pub const Button = enum { left, right, middle };
};

/// A turn of the mouse wheel, or a scroll on a touchpad.
pub const Wheel = struct {
    position: Point,
    /// In lines. Positive goes to the end of the content: down and right.
    delta: Point,
    modifiers: Modifiers = .{},
};

/// A key that went down or up.
pub const KeyPress = struct {
    /// What the keyboard layout says this key is. Shortcuts use it.
    key: Key,
    /// Where the key is, named by the US layout. Games use it.
    physical: Key = .unknown,
    modifiers: Modifiers = .{},
    is_repeat: bool = false,
};

/// AltGr is none of these: it types characters.
pub const Modifiers = packed struct(u4) {
    ctrl: bool = false,
    shift: bool = false,
    alt: bool = false,
    /// The Windows or Command key.
    super: bool = false,
};

/// What the pointer looks like. `Ui.output` says which one to show.
pub const Cursor = enum {
    default,
    /// A hand over something clickable.
    pointer,
    text,
    grabbing,
    resize_horizontal,
    resize_vertical,
    /// From the top left to the bottom right corner.
    resize_down,
    /// From the bottom left to the top right corner.
    resize_up,
};

// zig fmt: off
/// Named after the US layout.
pub const Key = enum {
    unknown,
    a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p, q, r, s, t, u, v, w, x, y, z,
    digit_0, digit_1, digit_2, digit_3, digit_4, digit_5, digit_6, digit_7, digit_8, digit_9,
    f1, f2, f3, f4, f5, f6, f7, f8, f9, f10, f11, f12,
    escape, enter, tab, backspace, insert, delete, space,
    left, right, up, down, page_up, page_down, home, end,
    caps_lock, scroll_lock, num_lock,
    left_shift, right_shift, left_ctrl, right_ctrl, left_alt, right_alt, left_super, right_super,
    minus, equal, left_bracket, right_bracket, backslash, semicolon, apostrophe, grave, comma, period, slash,
    keypad_0, keypad_1, keypad_2, keypad_3, keypad_4, keypad_5, keypad_6, keypad_7, keypad_8, keypad_9,
    keypad_decimal, keypad_divide, keypad_multiply, keypad_subtract, keypad_add, keypad_enter,
};
// zig fmt: on
