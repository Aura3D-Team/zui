//! Runs an action. Shows its text, or any children laid over each other.

const Button = @This();

const draw = @import("../draw.zig");
const geometry = @import("../geometry.zig");
const Control = @import("Control.zig");
const Label = @import("Label.zig");
const Signal = @import("../signal.zig").Signal;
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");

widget: Widget,
control: Control = .{},
label: ?*Label = null,
/// The pointer was pressed and released on it, or Enter or Space was pressed while it had the focus.
clicked: Signal(void),

/// What it starts with.
pub const Options = struct {
    text: []const u8 = "",
    /// What a screen reader says when there is no text. Not copied.
    name: []const u8 = "",
};

pub fn init(self: *Button, ui: *Ui, options: Options) Widget.Error!void {
    self.* = .{ .widget = .init(Button, ui), .clicked = .init(ui.allocator) };
    self.widget.part = .button;
    self.widget.role = .button;
    self.widget.name = options.name;
    Control.prepare(&self.widget);
    if (options.text.len > 0) try self.setText(options.text);
}

/// Copies `text`.
pub fn setText(self: *Button, text: []const u8) Widget.Error!void {
    const label = self.label orelse try self.widget.add(Label, .{ .alignment = .center });
    self.label = label;
    try label.setText(text);
    self.widget.name = label.text;
}

pub fn deinit(self: *Button) void {
    self.clicked.deinit();
}

pub fn insets(self: *const Button) geometry.Thickness {
    return Control.insets(&self.widget);
}

pub fn measure(self: *Button, space: geometry.Size) Widget.Error!geometry.Size {
    return (try self.widget.measureChildren(space)).max(.{ .height = Control.rowHeight(&self.widget) });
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
    try self.control.paint(&self.widget, self.widget.bounds, false, list);
}
