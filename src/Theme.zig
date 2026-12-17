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
    button,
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
    /// What says "this one": the focus ring.
    accent: Color = .transparent,
    radius: f32 = 0,
    /// Room at the left and right of the content, on top of the widget's own padding.
    padding: f32 = 0,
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
};

/// The colors a whole theme is made from. The values are linear, as in `Color.linear`.
pub const Palette = struct {
    panel: Color,
    surface: Color,
    surface_hovered: Color,
    surface_active: Color,
    accent: Color,
    border: Color,

    pub const dark: Palette = .{
        .panel = .linear(0.09, 0.10, 0.12, 0.94),
        .surface = .linear(0.20, 0.22, 0.27, 1),
        .surface_hovered = .linear(0.27, 0.30, 0.37, 1),
        .surface_active = .linear(0.20, 0.45, 0.75, 1),
        .accent = .linear(0.24, 0.52, 0.85, 1),
        .border = .linear(1, 1, 1, 0.12),
    };

    pub const light: Palette = .{
        .panel = .linear(0.94, 0.94, 0.96, 0.97),
        .surface = .linear(0.88, 0.89, 0.92, 1),
        .surface_hovered = .linear(0.80, 0.82, 0.86, 1),
        .surface_active = .linear(0.36, 0.58, 0.88, 1),
        .accent = .linear(0.18, 0.45, 0.80, 1),
        .border = .linear(0, 0, 0, 0.16),
    };
};

pub fn init(palette: Palette) Theme {
    const metrics: Metrics = .{};
    return .{
        .metrics = metrics,
        .parts = .init(.{
            .container = .{},
            .panel = .{ .surface = .flat(palette.panel), .accent = palette.accent },
            .button = .{
                .surface = .{
                    .normal = palette.surface,
                    .hovered = palette.surface_hovered,
                    .active = palette.surface_active,
                },
                .border = palette.border,
                .accent = palette.accent,
                .radius = metrics.radius,
                .padding = 6,
            },
        }),
    };
}
