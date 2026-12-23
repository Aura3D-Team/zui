//! Children in rows and columns that line up, as in a form. Each says where it is in `layout().cell`.
//!
//! ```zig
//! const form = try panel.widget.add(zui.widgets.Grid, .{ .columns = &.{ .auto, .{ .fill = 1 } }, .gap = 6 });
//! (try form.widget.add(Label, .{ .text = "Name" })).widget.layout().cell = .{};
//! (try form.widget.add(TextField, .{})).widget.layout().cell = .{ .column = 1 };
//! ```
//!
//! An `.auto` track is as large as its largest child that spans no other track, and `.fill` tracks share what is left.

const Grid = @This();

const std = @import("std");
const geometry = @import("../geometry.zig");
const layout = @import("../layout.zig");
const flex = layout.flex;
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");
const Rect = geometry.Rect;
const Size = geometry.Size;

widget: Widget,
options: Options,
/// `measure` fills them and `arrange` reads them.
columns: std.ArrayList(flex.Item) = .empty,
rows: std.ArrayList(flex.Item) = .empty,

/// What it starts with.
pub const Options = struct {
    /// Tracks past the last one are `.auto`. Not copied.
    columns: []const layout.Length = &.{},
    rows: []const layout.Length = &.{},
    /// Between each two tracks.
    gap: f32 = 0,
};

pub fn init(self: *Grid, ui: *Ui, options: Options) Widget.Error!void {
    self.* = .{ .widget = .init(Grid, ui), .options = options };
    self.widget.role = .group;
}

pub fn deinit(self: *Grid) void {
    self.columns.deinit(self.widget.ui.allocator);
    self.rows.deinit(self.widget.ui.allocator);
}

pub fn measure(self: *Grid, space: Size) Widget.Error!Size {
    const gap = self.options.gap;
    var counts: [2]usize = .{ self.options.columns.len, self.options.rows.len };
    var node = self.widget.first_child;
    while (node) |child| : (node = child.next) {
        const cell = child.spec.cell;
        counts = .{ @max(counts[0], cell.column + cell.column_span), @max(counts[1], cell.row + cell.row_span) };
    }
    try self.prepare(&self.columns, self.options.columns, counts[0], space.width);
    try self.prepare(&self.rows, self.options.rows, counts[1], space.height);

    // Columns first: how high a child is depends on how wide it may be.
    const columns = self.columns.items;
    node = self.widget.first_child;
    while (node) |child| : (node = child.next) {
        const size = try child.measureIn(.{ .width = space.width, .height = std.math.inf(f32) });
        const cell = child.spec.cell;
        if (cell.column_span == 1) grow(&columns[cell.column], size.width);
    }
    const is_bounded = !std.math.isInf(space.width);
    if (is_bounded) flex.distribute(columns, space.width - flex.gaps(columns.len, gap));

    const rows = self.rows.items;
    node = self.widget.first_child;
    while (node) |child| : (node = child.next) {
        const cell = child.spec.cell;
        const width = if (is_bounded) extent(columns, cell.column, cell.column_span, gap)[1] else space.width;
        const size = try child.measureIn(.{ .width = width, .height = std.math.inf(f32) });
        if (cell.row_span == 1) grow(&rows[cell.row], size.height);
    }
    return .{ .width = flex.total(columns, .base, gap), .height = flex.total(rows, .base, gap) };
}

pub fn arrange(self: *Grid, content: Rect) Widget.Error!void {
    const gap = self.options.gap;
    const size = content.size();
    const columns = self.columns.items;
    const rows = self.rows.items;
    flex.distribute(columns, size.width - flex.gaps(columns.len, gap));
    flex.distribute(rows, size.height - flex.gaps(rows.len, gap));
    var node = self.widget.first_child;
    while (node) |child| : (node = child.next) {
        const cell = child.spec.cell;
        const x, const width = extent(columns, cell.column, cell.column_span, gap);
        const y, const height = extent(rows, cell.row, cell.row_span, gap);
        try child.arrangeIn(.fromSize(content.min.add(.{ .x = x, .y = y }), .{ .width = width, .height = height }));
    }
}

fn prepare(self: *Grid, items: *std.ArrayList(flex.Item), tracks: []const layout.Length, count: usize, space: f32) Widget.Error!void {
    try items.resize(self.widget.ui.allocator, count);
    for (items.items, 0..) |*item, i| {
        const track: layout.Length = if (i < tracks.len) tracks[i] else .auto;
        item.* = switch (track) {
            .auto => .{},
            .fill => |weight| .{ .weight = weight },
            // `max` keeps the children from making it larger.
            .px, .percent => if (track.resolve(space)) |fixed| .{ .base = fixed, .max = fixed } else .{},
        };
    }
}

fn grow(track: *flex.Item, length: f32) void {
    track.base = @min(track.max, @max(track.base, length));
}

/// Where a run of tracks begins, and how long it is with the gaps inside.
fn extent(tracks: []const flex.Item, first: usize, span: usize, gap: f32) struct { f32, f32 } {
    const end = @min(first + @max(span, 1), tracks.len);
    const start = flex.total(tracks[0..first], .length, gap) + if (first > 0) gap else 0;
    return .{ start, flex.total(tracks[first..end], .length, gap) };
}
