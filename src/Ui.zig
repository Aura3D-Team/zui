//! One interface: owns the widgets, takes the input, and says what to draw. It opens no window and draws nothing.
//!
//! ```zig
//! var glyphs: zui.text.GlyphCache = try .init(allocator);
//! var ui: zui.Ui = .init(allocator, .{ .font = &.builtin, .glyphs = &glyphs });
//! defer ui.deinit();
//! const column = try ui.setContent(zui.widgets.Box, .{ .axis = .vertical });
//! const button = try column.widget.add(zui.widgets.Button, .{});
//! _ = try button.clicked.connect(&app, App.launch);
//!
//! // Each frame:
//! ui.resize(width, height, scale);
//! for (events) |event| if (!try ui.handle(event)) app.handle(event);
//! try ui.update(delta_seconds);
//! window.setCursor(ui.output().cursor);
//! if (ui.needsDraw()) draw((try ui.paint()).instances.items);
//! ```
//!
//! Widgets point to it, so it must not move once it has content. One interface belongs to one thread.

const Ui = @This();

const std = @import("std");
const draw = @import("draw.zig");
const event_types = @import("event.zig");
const geometry = @import("geometry.zig");
const input = @import("input.zig");
const Overlay = @import("Overlay.zig");
const signal = @import("signal.zig");
const text = @import("text.zig");
const Theme = @import("Theme.zig");
const Widget = @import("Widget.zig");
const Error = Widget.Error;

allocator: std.mem.Allocator,
font: *const text.Font,
/// Change it through `setTheme`.
theme: Theme,
content: ?*Widget = null,
/// Menus, lists and dialogs in front of the content.
overlay: Overlay = .{},
clipboard: ?Clipboard,
list: draw.List,

/// In logical pixels.
size: geometry.Size = .{},
/// Device pixels per logical pixel.
scale: f32 = 1,

pointer: input.Pointer = .{},
focus: input.Focus = .{},
shortcuts: std.ArrayList(BoundShortcut) = .empty,

ticking: std.DoublyLinkedList = .{},
/// The one that `update` ticks next. `stopTicking` moves it on, so a tick may end any other.
next_tick: ?*std.DoublyLinkedList.Node = null,
/// Removed widgets, linked by `Widget.next`.
trash: ?*Widget = null,

needs_layout: bool = true,
/// Counts the changes that every widget has to be measured again for: a new theme or scale.
epoch: u32 = 1,
needs_hover: bool = false,
needs_paint: bool = true,
/// A widget may be on the stack, so nothing is freed.
is_busy: bool = false,

const BoundShortcut = struct { shortcut: input.Shortcut, listener: signal.Listener(void) };

/// Everything a pointer names has to outlive the interface.
pub const Options = struct {
    font: *const text.Font,
    /// Interfaces and lists that one renderer draws can share it.
    glyphs: *text.GlyphCache,
    theme: Theme = .init(.dark),
    /// Without one, text fields neither copy nor paste.
    clipboard: ?Clipboard = null,
};

/// The system's clipboard, through the window library.
pub const Clipboard = struct {
    context: *anyopaque,
    /// The caller frees the result. Null when there is no text.
    read: *const fn (context: *anyopaque, allocator: std.mem.Allocator) ?[]u8,
    write: *const fn (context: *anyopaque, bytes: []const u8) void,
};

/// What the window should do, as of the last `update`. Nothing here is urgent: compare it with the last one and pass on
/// what changed.
pub const Output = struct {
    cursor: event_types.Cursor,
    /// Where text is being typed, in pixels of the surface. The system's text input should be on there, and off while
    /// this is null. On a phone that is the keyboard on the screen.
    text_input: ?geometry.Rect,
};

pub fn init(allocator: std.mem.Allocator, options: Options) Ui {
    return .{ .allocator = allocator, .font = options.font, .theme = options.theme, .clipboard = options.clipboard, .list = .init(allocator, options.glyphs) };
}

pub fn deinit(self: *Ui) void {
    if (self.content) |content| content.remove();
    self.overlay.deinit(self);
    self.emptyTrash();
    self.shortcuts.deinit(self.allocator);
    self.list.deinit();
}

/// Makes the widget that fills the surface, in place of the one before.
pub fn setContent(self: *Ui, comptime W: type, options: W.Options) Error!*W {
    const new = try self.create(W, options);
    if (self.content) |old| old.remove();
    self.content = &new.widget;
    self.needs_layout = true;
    return new;
}

/// The new look shows with the next `paint`.
pub fn setTheme(self: *Ui, theme: Theme) void {
    self.theme = theme;
    self.epoch += 1;
    self.needs_layout = true;
}

/// Runs `callback` when the widget with the focus has no use for the keys itself.
pub fn addShortcut(
    self: *Ui,
    shortcut: input.Shortcut,
    context: anytype,
    comptime callback: signal.Listener(void).Callback(@TypeOf(context)),
) Error!void {
    try self.shortcuts.append(self.allocator, .{ .shortcut = shortcut, .listener = .init(context, callback) });
}

// The frame

/// The size of the surface in pixels, and how many of them a logical pixel is: the display's scale, times the zoom if
/// the app has one. Call it on every window event or every frame: without a change it is free.
pub fn resize(self: *Ui, width: u32, height: u32, scale: f32) void {
    std.debug.assert(scale > 0);
    const pixels: geometry.Size = .{ .width = @floatFromInt(width), .height = @floatFromInt(height) };
    const size = pixels.scale(1 / scale);
    if (std.meta.eql(size, self.size) and scale == self.scale) return;
    if (scale != self.scale) self.epoch += 1;
    self.size = size;
    self.scale = scale;
    self.needs_layout = true;
}

/// Takes one event. False when the interface had no use for it, so that it belongs to the app.
pub fn handle(self: *Ui, event: event_types.Event) Error!bool {
    // What the pointer is over depends on it.
    if (self.needs_layout) try self.arrange();
    const root = self.content orelse return false;
    std.debug.assert(!self.is_busy);
    self.is_busy = true;
    defer self.is_busy = false;

    switch (event) {
        // A dialog keeps everything from what is behind it.
        .pointer_move => |at| return self.pointer.move(self, self.toLogical(at)) or self.overlay.hasModal(),
        .pointer_down => |at| {
            if (self.overlay.dismissOutside(self.toLogical(at).position)) return true;
            const focused = self.focus.widget;
            const is_used = self.pointer.down(self, self.toLogical(at)) or self.overlay.hasModal();
            // A press elsewhere ends typing, unless it moved the focus itself.
            if (focused) |widget| if (self.focus.widget == widget and !widget.contains(self.pointer.press.target))
                self.focus.set(null, .pointer);
            return is_used;
        },
        .pointer_up => |at| return self.pointer.up(self, self.toLogical(at)) or self.overlay.hasModal(),
        .pointer_cancel, .focus_lost => {
            self.pointer.cancel();
            return false;
        },
        .pointer_leave => {
            self.pointer.leave();
            return false;
        },
        .wheel => |at| {
            const widget = self.widgetAt(at.position.scale(1 / self.scale)) orelse return self.overlay.hasModal();
            return widget.bubble(.{ .wheel = self.toLogical(at) });
        },
        .key_down => |press| {
            if (self.focus.widget) |widget| if (widget.bubble(.{ .key_down = press })) return true;
            if (press.key == .escape and self.overlay.dismissTop()) return true;
            for (self.shortcuts.items) |bound| if (bound.shortcut.matches(press)) {
                bound.listener.call({});
                return true;
            };
            if (press.key != .tab or self.content != root) return false;
            return self.focus.move(self.overlay.focusScope() orelse root, if (press.modifiers.shift) .previous else .next);
        },
        .key_up => |press| return if (self.focus.widget) |widget| widget.bubble(.{ .key_up = press }) else false,
        .text => |typed| return if (self.focus.widget) |widget| widget.bubble(.{ .text = typed }) else false,
    }
}

/// Moves animations on, brings the layout up to date and frees removed widgets. Once a frame, after the events, and not
/// from a callback.
pub fn update(self: *Ui, delta_seconds: f32) Error!void {
    std.debug.assert(!self.is_busy);
    self.emptyTrash();
    {
        self.is_busy = true;
        defer self.is_busy = false;
        self.next_tick = self.ticking.first;
        while (self.next_tick) |node| {
            self.next_tick = node.next;
            const widget: *Widget = @fieldParentPtr("animation", node);
            if (!widget.vtable.tick(widget, delta_seconds)) self.stopTicking(widget);
        }
    }
    if (self.needs_layout) try self.arrange();
    if (self.needs_hover) {
        self.needs_hover = false;
        self.pointer.refresh(self);
    }
}

/// What the window should do now. See `Output`.
pub fn output(self: *const Ui) Output {
    const cursor = cursor: {
        var node = self.pointer.captured orelse self.pointer.hovered;
        while (node) |widget| : (node = widget.parent) {
            if (widget.cursor != .default) break :cursor if (widget.isActive()) widget.cursor else .default;
        }
        break :cursor .default;
    };
    const caret = if (self.focus.widget) |widget| widget.caret else null;
    return .{ .cursor = cursor, .text_input = if (caret) |rect| rect.scale(self.scale) else null };
}

/// False when the last picture is still right. The app can then skip the frame, and sleep until the next event.
pub fn needsDraw(self: *const Ui) bool {
    return self.needs_paint or self.needs_layout or self.ticking.first != null;
}

/// What to draw. Only painted again when something changed, so it is cheap to call every frame. Valid until the next
/// call.
pub fn paint(self: *Ui) Error!*const draw.List {
    if (self.needs_layout) try self.arrange();
    // A full glyph cache starts over, and what is already painted with it is wrong. Then it is painted once more: if
    // not even one picture fits, the rest shows next time.
    for (0..2) |_| {
        if (!self.needs_paint and self.list.generation == self.list.glyphs.generation) break;
        self.list.begin(self.surface(), self.scale);
        if (self.content) |content| try content.paintTree(&self.list);
        for (self.overlay.entries.items) |entry| try entry.widget.paintTree(&self.list);
        self.needs_paint = false;
    }
    return &self.list;
}

// For widgets

/// Makes a widget that is in no tree yet. `Widget.add` and `setContent` put it there. When `W.init` fails, the children
/// it added go too, and it frees what else it made: `W.deinit` does not run.
pub fn create(self: *Ui, comptime W: type, options: W.Options) Error!*W {
    const widget = try self.allocator.create(W);
    errdefer self.allocator.destroy(widget);
    // Without children, should `init` fail before it sets this.
    widget.widget = .init(W, self);
    errdefer widget.widget.removeChildren();
    try widget.init(self, options);
    return widget;
}

/// The deepest widget at a point, in front first. Null also where a dialog covers the others.
pub fn widgetAt(self: *const Ui, point: geometry.Point) ?*Widget {
    var i = self.overlay.entries.items.len;
    while (i > 0) {
        i -= 1;
        const entry = self.overlay.entries.items[i];
        if (input.hit_test.pick(entry.widget, point)) |widget| return widget;
        if (entry.popup.is_modal) return null;
    }
    return input.hit_test.pick(self.content orelse return null, point);
}

/// Focus, hover and press leave `subtree`, because it goes away, hides or is disabled. Its popups close.
pub fn letGo(self: *Ui, subtree: *Widget) void {
    self.overlay.letGo(subtree);
    self.pointer.letGo(subtree);
    if (subtree.contains(self.focus.widget)) self.focus.set(null, .program);
    self.needs_hover = true;
}

/// Frees `subtree` later, when no callback can be using it.
pub fn throwAway(self: *Ui, subtree: *Widget) void {
    self.stopTree(subtree);
    subtree.next = self.trash;
    self.trash = subtree;
    self.needs_layout = true;
}

/// For `Widget.animate`.
pub fn startTicking(self: *Ui, widget: *Widget) void {
    if (widget.is_animating) return;
    widget.is_animating = true;
    // In front, where a running `update` has already been.
    self.ticking.prepend(&widget.animation);
}

fn stopTicking(self: *Ui, widget: *Widget) void {
    if (!widget.is_animating) return;
    widget.is_animating = false;
    if (self.next_tick == &widget.animation) self.next_tick = widget.animation.next;
    self.ticking.remove(&widget.animation);
}

fn stopTree(self: *Ui, widget: *Widget) void {
    self.stopTicking(widget);
    var node = widget.first_child;
    while (node) |child| : (node = child.next) self.stopTree(child);
}

fn emptyTrash(self: *Ui) void {
    while (self.trash) |widget| {
        self.trash = widget.next;
        widget.destroy(self.allocator);
    }
}

fn arrange(self: *Ui) Error!void {
    // First: a widget that hears of its focus meanwhile may ask for another layout.
    self.needs_layout = false;
    errdefer self.needs_layout = true;
    if (self.content) |content| {
        _ = try content.measureIn(self.size);
        try content.arrangeIn(self.surface());
    }
    try self.overlay.arrange(self.surface());
    self.needs_hover = true;
    self.needs_paint = true;
}

fn surface(self: *const Ui) geometry.Rect {
    return .fromSize(.{}, self.size);
}

fn toLogical(self: *const Ui, at: anytype) @TypeOf(at) {
    var logical = at;
    logical.position = at.position.scale(1 / self.scale);
    return logical;
}
