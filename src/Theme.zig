//! All the looks in one place: a `Style` per `Part`, made from a `Palette`, and the `Metrics` they share.
//!
//! ```zig
//! ui.setTheme(.init(.light));                                   // the whole interface
//! theme.parts.getPtr(.button).radius = 8;                       // every button
//! button.widget.style().surface = .flat(.hex("#a83238"));       // this one
//! ```

const Theme = @This();

const std = @import("std");
const Color = @import("color.zig").Color;

parts: std.EnumArray(Part, Style),
metrics: Metrics,

/// What has a look of its own.
pub const Part = enum {
    /// Only there for layout. It draws nothing.
    container,
    /// A surface with other widgets on it.
    panel,
    title_bar,
    label,
    button,
    checkbox,
    radio,
    slider,
    progress_bar,
    text_field,
    dropdown,
    /// A row in a menu or in the list of a dropdown.
    menu_item,
    /// What menus and lists lie on.
    popup,
    selectable,
    header,
    tree_node,
    tab,
    separator,
    scroll_view,
    scroll_track,
    scroll_thumb,
};

/// One color per state. What "active" means is up to the widget: for a button, held down.
pub const ColorSet = struct {
    normal: Color = .transparent,
    hovered: Color = .transparent,
    active: Color = .transparent,

    /// The same in every state.
    pub fn flat(color: Color) ColorSet {
        return .{ .normal = color, .hovered = color, .active = color };
    }
};

/// Invisible unless told otherwise.
pub const Style = struct {
    surface: ColorSet = .{},
    border: Color = .transparent,
    border_width: f32 = 0,
    text: Color = .transparent,
    /// What says "this one": the focus ring, a check mark, the filled part of a slider.
    accent: Color = .transparent,
    radius: f32 = 0,
    /// Room at the left and right of the content, on top of the widget's own padding.
    padding: f32 = 0,
    /// Of a check mark's box, in rows.
    mark: f32 = 0,
    /// The least height. Null is `Metrics.row_height`.
    height: ?f32 = null,

    /// `self` with every field that `over` sets.
    pub fn with(self: Style, over: Override) Style {
        var style = self;
        inline for (@typeInfo(Style).@"struct".field_names) |name| {
            if (@field(over, name)) |value| @field(style, name) = value;
        }
        return style;
    }
};

/// `Style` with every field optional: what one widget changes about its `Part`.
pub const Override = Override: {
    const style = @typeInfo(Style).@"struct";
    var types: [style.field_names.len]type = undefined;
    var attributes: [style.field_names.len]std.builtin.Type.Struct.FieldAttributes = undefined;
    for (&types, &attributes, style.field_types) |*Field, *attribute, Value| {
        Field.* = ?Value;
        attribute.* = .{ .default_value_ptr = &@as(?Value, null) };
    }
    break :Override @Struct(.auto, null, style.field_names, &types, &attributes);
};

/// Logical pixels and seconds.
pub const Metrics = struct {
    /// Of one control, so that a column of them has one rhythm.
    row_height: f32 = 22,
    radius: f32 = 3,
    /// How long a color takes to change under the pointer. 0 for people who asked for less motion.
    hover_seconds: f32 = 0.11,
    disabled_opacity: f32 = 0.4,
    font_size: f32 = 14,
    /// Of the children of a tree node.
    indent: f32 = 12,
    scrollbar_width: f32 = 10,
    /// Of an arrow, in rows.
    arrow: f32 = 0.42,
    /// How long the mark under a tab and a scrolled page take to get there.
    slide_seconds: f32 = 0.14,
};

/// The colors a whole theme is made from. The values are linear, as in `Color.linear`.
pub const Palette = struct {
    panel: Color,
    title_bar: Color,
    popup: Color,
    text: Color,
    surface: Color,
    surface_hovered: Color,
    surface_active: Color,
    accent: Color,
    border: Color,

    /// Light text on dark panels.
    pub const dark: Palette = .{
        .panel = .linear(0.09, 0.10, 0.12, 0.94),
        .title_bar = .linear(0.16, 0.18, 0.22, 1),
        .popup = .linear(0.05, 0.05, 0.07, 0.96),
        .text = .linear(0.92, 0.93, 0.95, 1),
        .surface = .linear(0.20, 0.22, 0.27, 1),
        .surface_hovered = .linear(0.27, 0.30, 0.37, 1),
        .surface_active = .linear(0.20, 0.45, 0.75, 1),
        .accent = .linear(0.24, 0.52, 0.85, 1),
        .border = .linear(1, 1, 1, 0.12),
    };

    /// Dark text on light panels.
    pub const light: Palette = .{
        .panel = .linear(0.94, 0.94, 0.96, 0.97),
        .title_bar = .linear(0.85, 0.86, 0.89, 1),
        .popup = .linear(0.99, 0.99, 1, 0.98),
        .text = .linear(0.10, 0.11, 0.13, 1),
        .surface = .linear(0.88, 0.89, 0.92, 1),
        .surface_hovered = .linear(0.80, 0.82, 0.86, 1),
        .surface_active = .linear(0.36, 0.58, 0.88, 1),
        .accent = .linear(0.18, 0.45, 0.80, 1),
        .border = .linear(0, 0, 0, 0.16),
    };
};

pub fn init(palette: Palette) Theme {
    const metrics: Metrics = .{};
    // Every part starts as the same control and then says how it differs, so one nobody thought about still fits in.
    const control: Style = .{
        .surface = .{ .normal = palette.surface, .hovered = palette.surface_hovered, .active = palette.surface_active },
        .text = palette.text,
        .accent = palette.accent,
        .radius = metrics.radius,
        .padding = 6,
    };
    const plain: Style = .{ .text = palette.text, .accent = palette.accent };
    const row: ColorSet = .{ .hovered = palette.surface_hovered, .active = palette.surface_active };
    // Larger than any widget, so its ends are round.
    const pill = 1e6;
    const checkbox = control.with(.{ .surface = .{
        .normal = palette.surface,
        .hovered = palette.surface_hovered,
        .active = palette.surface_hovered,
    }, .padding = 8, .mark = 0.73 });
    const input: ColorSet = .{ .normal = palette.surface, .hovered = palette.surface_hovered, .active = palette.surface };

    return .{ .metrics = metrics, .parts = .init(.{
        .container = plain,
        .panel = plain.with(.{ .surface = .flat(palette.panel) }),
        .title_bar = plain.with(.{ .surface = .flat(palette.title_bar) }),
        .label = plain,
        .button = control.with(.{ .border = palette.border }),
        .checkbox = checkbox,
        .radio = checkbox.with(.{ .radius = pill, .mark = 0.64 }),
        .slider = control.with(.{ .surface = input }),
        .progress_bar = control.with(.{ .surface = .flat(palette.surface), .radius = pill, .padding = 0 }),
        .text_field = control.with(.{ .surface = input, .border = palette.border, .border_width = 1, .padding = 4 }),
        .dropdown = control.with(.{ .padding = 4 }),
        .menu_item = control.with(.{ .surface = row, .radius = 0, .padding = 4 }),
        .popup = control.with(.{ .surface = .flat(palette.popup), .border = palette.border, .border_width = 1, .padding = 4 }),
        .selectable = control.with(.{ .surface = row, .padding = 4 }),
        .header = control.with(.{ .surface = .{
            .normal = palette.title_bar,
            .hovered = palette.surface_hovered,
            .active = palette.surface_hovered,
        } }),
        .tree_node = control.with(.{ .surface = row, .padding = 2 }),
        .tab = control.with(.{ .padding = 8 }),
        .separator = plain.with(.{ .surface = .flat(palette.border) }),
        .scroll_view = plain.with(.{ .surface = .flat(.linear(0, 0, 0, 0.25)) }),
        .scroll_track = plain.with(.{ .surface = .flat(palette.border.fade(0.5)) }),
        .scroll_thumb = control.with(.{ .radius = pill }),
    }) };
}
