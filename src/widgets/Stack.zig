//! Children on top of each other in the same rectangle, the last one in front: badges on icons, text over images. As
//! large as its largest child; each child aligns itself inside.

const Stack = @This();

const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");

/// What every widget does unless it says otherwise.
widget: Widget,

/// Nothing: it only holds children.
pub const Options = struct {};

pub fn init(self: *Stack, ui: *Ui, _: Options) Widget.Error!void {
    self.* = .{ .widget = .init(Stack, ui) };
    self.widget.role = .group;
}
