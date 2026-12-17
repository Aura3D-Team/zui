//! Runs an action. Holds any children, laid over each other.

const Button = @This();

const draw = @import("../draw.zig");
const geometry = @import("../geometry.zig");
const Control = @import("Control.zig");
const Signal = @import("../signal.zig").Signal;
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");

widget: Widget,
control: Control = .{},
/// The pointer was pressed and released on it, or Enter or Space was pressed while it had the focus.
clicked: Signal(void),

pub const Options = struct {
    /// What a screen reader says. Not copied.
    name: []const u8 = "",
};

pub fn init(self: *Button, ui: *Ui, options: Options) Widget.Error!void {
    self.* = .{ .widget = .init(Button, ui), .clicked = .init(ui.allocator) };
    self.widget.part = .button;
    self.widget.role = .button;
    self.widget.name = options.name;
    Control.prepare(&self.widget);
}

pub fn deinit(self: *Button) void {
    self.clicked.deinit();
}

pub fn insets(self: *const Button) geometry.Thickness {
    var around = self.widget.spec.padding;
    const padding = self.widget.resolvedStyle().padding;
    around.left += padding;
    around.right += padding;
    return around;
}

/// At least one row high, so that a column of buttons has one rhythm.
pub fn measure(self: *Button, space: geometry.Size) Widget.Error!geometry.Size {
    const row = self.widget.resolvedStyle().height orelse self.widget.ui.theme.metrics.row_height;
    return (try self.widget.measureChildren(space)).max(.{ .height = row });
}

pub fn event(self: *Button, what: Widget.Event) bool {
    switch (self.control.event(&self.widget, what)) {
        .ignored => return false,
        .handled => {},
        .activated => self.clicked.emit({}),
    }
    return true;
}

pub fn tick(self: *Button, delta_seconds: f32) bool {
    return self.control.tick(&self.widget, delta_seconds);
}

pub fn paint(self: *Button, list: *draw.List) Widget.Error!void {
    try self.control.paint(&self.widget, self.widget.resolvedStyle(), list);
}
