//! A retained interface toolkit. It knows no window library and no GPU API: events come in as `Event`, and what to draw
//! goes out as an array of rectangles. Start at `Ui`.

const std = @import("std");

/// Of this package, as its `build.zig.zon` says.
pub const version = @import("build_options").zui_version;

pub const Ui = @import("Ui.zig");
pub const Widget = @import("Widget.zig");
pub const widgets = @import("widgets.zig");
pub const Theme = @import("Theme.zig");

pub const Event = event.Event;
pub const Color = @import("color.zig").Color;
pub const Property = @import("property.zig").Property;
pub const Signal = signal.Signal;

pub const accessibility = @import("accessibility.zig");
pub const animation = @import("animation.zig");
pub const draw = @import("draw.zig");
pub const event = @import("event.zig");
pub const geometry = @import("geometry.zig");
pub const input = @import("input.zig");
pub const layout = @import("layout.zig");
pub const signal = @import("signal.zig");
pub const text = @import("text.zig");

test {
    std.testing.refAllDecls(@This());
    std.testing.refAllDecls(widgets);
    std.testing.refAllDecls(draw);
    std.testing.refAllDecls(text);
}
