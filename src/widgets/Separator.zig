//! A thin line between groups: across a column, and down a row.

const Separator = @This();

const geometry = @import("../geometry.zig");
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");

widget: Widget,

/// Nothing: it follows the axis of its box.
pub const Options = struct {};

pub fn init(self: *Separator, ui: *Ui, _: Options) Widget.Error!void {
    self.* = .{ .widget = .init(Separator, ui) };
    self.widget.part = .separator;
}

/// One pixel each way. The parent stretches it along one of them.
pub fn measure(self: *Separator, _: geometry.Size) Widget.Error!geometry.Size {
    const pixel = 1 / self.widget.ui.scale;
    return .{ .width = pixel, .height = pixel };
}
