//! Several pages in the same place, with a row of tabs above. Left and Right change the tab while the row has the focus.

const TabView = @This();

const draw = @import("../draw.zig");
const geometry = @import("../geometry.zig");
const Box = @import("Box.zig");
const Property = @import("../property.zig").Property;
const Selectable = @import("Selectable.zig");
const Stack = @import("Stack.zig");
const Transition = @import("../animation.zig").Transition;
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");

widget: Widget,
/// Holds `bar` over `pages`.
column: *Box,
bar: *Box,
/// All in the same place. Only the current one shows, and the others keep their state.
pages: *Stack,
current: Property(usize),
/// The line under the current tab: where it begins, and how long it is.
mark: [2]Transition = .{ .{}, .{} },

/// Nothing: pages are added one by one.
pub const Options = struct {};

pub fn init(self: *TabView, ui: *Ui, _: Options) Widget.Error!void {
    self.* = .{
        .widget = .init(TabView, ui),
        .column = undefined,
        .bar = undefined,
        .pages = undefined,
        .current = .init(ui.allocator, 0),
    };
    self.widget.role = .group;
    self.column = try self.widget.add(Box, .{});
    self.bar = try self.column.widget.add(Box, .{ .axis = .horizontal, .gap = 2 });
    self.pages = try self.column.widget.add(Stack, .{});
    self.pages.widget.layout().height = .{ .fill = 1 };
    _ = try self.current.changed.connect(self, show);
}

pub fn deinit(self: *TabView) void {
    self.current.deinit();
}

/// Returns the page.
pub fn addTab(self: *TabView, title: []const u8) Widget.Error!*Box {
    const tab = try self.bar.widget.add(Selectable, .{ .text = title, .part = .tab });
    tab.widget.role = .tab;
    _ = try tab.activated.connect(self, take);
    const page = try self.pages.widget.add(Box, .{});
    self.show(self.current.value);
    return page;
}

pub fn arrange(self: *TabView, content: geometry.Rect) Widget.Error!void {
    try self.column.widget.arrangeIn(content);
    const tab = self.bar.widget.childAt(self.current.value) orelse return;
    // It slides to another tab, but goes along at once when the layout moves.
    const is_first = self.mark[1].target == 0;
    const seconds = if (is_first) 0 else self.widget.ui.theme.metrics.slide_seconds;
    const goal = [2]f32{ tab.bounds.min.x - content.min.x, tab.bounds.size().width };
    for (&self.mark, goal) |*mark, target| if (mark.target != target) mark.start(target, seconds);
    self.widget.animate();
}

pub fn event(self: *TabView, what: Widget.Event) bool {
    if (what != .key_down or !self.bar.widget.contains(self.widget.ui.focus.widget)) return false;
    const last = self.bar.widget.childCount() - 1;
    self.current.set(switch (what.key_down.key) {
        .left => self.current.value -| 1,
        .right => @min(self.current.value + 1, last),
        else => return false,
    });
    self.bar.widget.childAt(self.current.value).?.takeFocus(.keyboard);
    return true;
}

pub fn tick(self: *TabView, delta_seconds: f32) bool {
    const x = self.mark[0].tick(delta_seconds);
    const width = self.mark[1].tick(delta_seconds);
    self.widget.ui.needs_paint = true;
    return x or width;
}

pub fn paint(self: *TabView, list: *draw.List) Widget.Error!void {
    const start = self.widget.contentRect().min.x + self.mark[0].value;
    const bottom = self.bar.widget.bounds.max.y;
    try list.rect(.{
        .min = .{ .x = start, .y = bottom },
        .max = .{ .x = start + self.mark[1].value, .y = bottom + 2 },
    }, .{ .fill = self.widget.ui.theme.parts.get(.tab).accent.fade(self.widget.opacity()) });
}

fn take(self: *TabView, tab: *Selectable) void {
    self.current.set(tab.widget.siblingIndex());
}

fn show(self: *TabView, current: usize) void {
    var i: usize = 0;
    var node = self.bar.widget.first_child;
    var pages = self.pages.widget.first_child;
    while (node) |tab| : (i += 1) {
        const page = pages orelse return; // `addTab` had no memory for it
        tab.as(Selectable).setSelected(i == current);
        page.setVisibility(if (i == current) .visible else .collapsed);
        node = tab.next;
        pages = page.next;
    }
}
