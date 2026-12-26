//! What every widget has: its place in the tree, its size, its state and its look. A widget type holds one as a field
//! named `widget` and adds the hooks it needs. Each hook is optional:
//!
//! ```zig
//! pub fn init(self: *W, ui: *Ui, options: W.Options) Error!void // fills in all of `self`
//! pub fn deinit(self: *W) void                  // frees what it owns, but not its children
//! pub fn measure(self: *W, space: Size) Error!Size // how big is the content? default: like the largest child
//! pub fn arrange(self: *W, content: Rect) Error!void // place the children. default: each gets all of it
//! pub fn insets(self: *const W) Thickness       // around the content. default: the padding
//! pub fn paint(self: *W, list: *draw.List) Error!void // without the children. default: the look of its `part`
//! pub fn event(self: *W, event: Widget.Event) bool // true stops it on its way up to the parents
//! pub fn hits(self: *const W, point: Point) bool // does the pointer touch it here? default: inside `bounds`
//! pub fn tick(self: *W, delta_seconds: f32) bool // after `animate`, each update. false ends it
//! ```
//!
//! The tree owns its widgets. A removed one is freed at the next `Ui.update`, so any widget may remove any other, or
//! itself, from inside a callback.

const Widget = @This();

const std = @import("std");
const accessibility = @import("accessibility.zig");
const draw = @import("draw.zig");
const event_types = @import("event.zig");
const geometry = @import("geometry.zig");
const layout_types = @import("layout.zig");
const Focus = @import("input/Focus.zig");
const Theme = @import("Theme.zig");
// lint: allow(import_cycle) a widget points to the interface that owns it
const Ui = @import("Ui.zig");
const Point = geometry.Point;
const Rect = geometry.Rect;
const Size = geometry.Size;

pub const Error = std.mem.Allocator.Error;

vtable: *const VTable,
ui: *Ui,

parent: ?*Widget = null,
first_child: ?*Widget = null,
last_child: ?*Widget = null,
previous: ?*Widget = null,
next: ?*Widget = null,

/// Change it through `layout`.
spec: layout_types.Spec = .{},
/// Where it is, in logical pixels of the surface. Known after `Ui.update`.
bounds: Rect = .{},
/// What `measureIn` found, without the margin.
measured: Size = .{},
/// The last layout: what it was for, and when, as `Ui.epoch` counts. The same again is skipped, with all that is inside.
/// 0 when it has to be done again: see `relayout`.
measured_for: Size = .{},
measured_at: u32 = 0,
/// The answer before the last one: a `Grid` asks each child about two spaces, every time.
earlier: struct { measured: Size = .{}, space: Size = .{}, at: u32 = 0 } = .{},
/// The space that the `measure` hook ran for last. What it kept for the `arrange` hook belongs to it.
prepared_for: Size = .{},
arranged_in: Rect = .{},
arranged_at: u32 = 0,

part: Theme.Part = .container,
/// Change it through `style`.
override: Theme.Override = .{},

visibility: Visibility = .visible,
is_enabled: bool = true,
/// Tab stops here.
is_focusable: bool = false,
/// Children are neither drawn nor touched outside the content.
clips_children: bool = false,
/// Shown while the pointer is over it. `default` leaves it to the parent.
cursor: event_types.Cursor = .default,
/// Where text is being typed. While this widget has the focus, the system's text input is on and opens here.
caret: ?Rect = null,

role: accessibility.Role = .none,
/// What a screen reader says. Not copied: it has to live as long as the widget.
name: []const u8 = "",

animation: std.DoublyLinkedList.Node = .{},
is_animating: bool = false,
is_removed: bool = false,

/// Whether it is drawn, and whether it takes up room.
pub const Visibility = enum {
    visible,
    /// Not drawn, but its place stays empty.
    hidden,
    /// As if it were not there.
    collapsed,
};

/// What reaches a widget. Positions are logical pixels of the surface, like `bounds`.
pub const Event = union(enum) {
    // These go to the widget under the pointer or with the focus, then to each parent until one returns true.
    pointer_move: event_types.Pointer,
    pointer_down: event_types.Pointer,
    pointer_up: event_types.Pointer,
    wheel: event_types.Wheel,
    key_down: event_types.KeyPress,
    key_up: event_types.KeyPress,
    text: []const u8,

    // These only tell. The answer is ignored.
    pointer_enter,
    pointer_leave,
    /// The press is over and did not become a click.
    pointer_cancel,
    /// A finger that pressed something inside this widget moved. True takes the press over: capture the pointer first.
    pointer_drag: Drag,
    focus_in: Focus.Reason,
    focus_out,
};

/// Where the finger is, and where it went down.
pub const Drag = struct { at: event_types.Pointer, pressed_at: Point };

/// The hooks of one widget type, or their defaults.
pub const VTable = struct {
    measure: *const fn (*Widget, Size) Error!Size,
    arrange: *const fn (*Widget, Rect) Error!void,
    insets: *const fn (*const Widget) geometry.Thickness,
    paint: *const fn (*Widget, *draw.List) Error!void,
    event: *const fn (*Widget, Event) bool,
    hits: *const fn (*const Widget, Point) bool,
    tick: *const fn (*Widget, f32) bool,
    destroy: *const fn (*Widget, std.mem.Allocator) void,

    fn of(comptime W: type) *const VTable {
        const hooks = struct {
            fn measure(widget: *Widget, space: Size) Error!Size {
                return widget.as(W).measure(space);
            }
            fn arrange(widget: *Widget, content: Rect) Error!void {
                return widget.as(W).arrange(content);
            }
            fn insets(widget: *const Widget) geometry.Thickness {
                return @as(*const W, @alignCast(@fieldParentPtr("widget", widget))).insets();
            }
            fn paint(widget: *Widget, list: *draw.List) Error!void {
                return widget.as(W).paint(list);
            }
            fn event(widget: *Widget, what: Event) bool {
                return widget.as(W).event(what);
            }
            fn hits(widget: *const Widget, point: Point) bool {
                return @as(*const W, @alignCast(@fieldParentPtr("widget", widget))).hits(point);
            }
            fn tick(widget: *Widget, delta_seconds: f32) bool {
                return widget.as(W).tick(delta_seconds);
            }
            fn destroy(widget: *Widget, allocator: std.mem.Allocator) void {
                const self = widget.as(W);
                if (@hasDecl(W, "deinit")) self.deinit();
                allocator.destroy(self);
            }
        };
        const table = struct {
            const vtable: VTable = .{
                .measure = if (@hasDecl(W, "measure")) hooks.measure else measureChildren,
                .arrange = if (@hasDecl(W, "arrange")) hooks.arrange else arrangeStacked,
                .insets = if (@hasDecl(W, "insets")) hooks.insets else padding,
                .paint = if (@hasDecl(W, "paint")) hooks.paint else paintSurface,
                .event = if (@hasDecl(W, "event")) hooks.event else ignore,
                .hits = if (@hasDecl(W, "hits")) hooks.hits else isInside,
                .tick = if (@hasDecl(W, "tick")) hooks.tick else stop,
                .destroy = hooks.destroy,
            };
        };
        return &table.vtable;
    }
};

/// For the `init` of the widget type `W`, which then sets what it wants different.
pub fn init(comptime W: type, ui: *Ui) Widget {
    return .{ .vtable = .of(W), .ui = ui };
}

/// The widget this one is part of. `W` has to be its type.
pub fn as(self: *Widget, comptime W: type) *W {
    // `W` may need more than its `widget`, as on 32-bit systems.
    return @alignCast(@fieldParentPtr("widget", self));
}

// The tree

/// Makes a widget and puts it after the other children. It belongs to the tree: end it with `remove`.
pub fn add(self: *Widget, comptime W: type, options: W.Options) Error!*W {
    const child = try self.ui.create(W, options);
    child.widget.parent = self;
    child.widget.previous = self.last_child;
    if (self.last_child) |last| last.next = &child.widget else self.first_child = &child.widget;
    self.last_child = &child.widget;
    self.relayout();
    return child;
}

/// Takes it and its children out of the tree. They stay readable until the next `Ui.update`. Does nothing the second
/// time.
pub fn remove(self: *Widget) void {
    if (self.is_removed) return;
    self.is_removed = true;
    self.ui.letGo(self);

    if (self.parent) |parent| {
        parent.relayout();
        if (self.previous) |previous| previous.next = self.next else parent.first_child = self.next;
        if (self.next) |next| next.previous = self.previous else parent.last_child = self.previous;
    } else if (self.ui.content == self) self.ui.content = null else self.ui.overlay.forget(self);
    self.parent = null;
    self.previous = null;
    self.ui.throwAway(self);
}

/// Like `remove`, for each child.
pub fn removeChildren(self: *Widget) void {
    while (self.first_child) |child| child.remove();
}

/// Counts them: not for every frame of a long list.
pub fn childCount(self: *const Widget) usize {
    var count: usize = 0;
    var node = self.first_child;
    while (node) |child| : (node = child.next) count += 1;
    return count;
}

/// The one that `index` children come before, or null.
pub fn childAt(self: *const Widget, index: usize) ?*Widget {
    var node = self.first_child;
    for (0..index) |_| node = (node orelse return null).next;
    return node;
}

/// Its place among its siblings.
pub fn siblingIndex(self: *const Widget) usize {
    var index: usize = 0;
    var node = self.previous;
    while (node) |sibling| : (node = sibling.previous) index += 1;
    return index;
}

/// Frees it and its children at once. Only `Ui` may, when nothing can point at them anymore.
pub fn destroy(self: *Widget, allocator: std.mem.Allocator) void {
    while (self.first_child) |child| {
        self.first_child = child.next;
        child.destroy(allocator);
    }
    self.vtable.destroy(self, allocator);
}

/// Also true for the widget itself.
pub fn contains(self: *const Widget, other: ?*const Widget) bool {
    var node = other;
    while (node) |widget| : (node = widget.parent) if (widget == self) return true;
    return false;
}

// Layout

/// Asks for a new layout of this widget, because its content or its children changed. Its neighbors are not measured
/// again, however many there are.
pub fn relayout(self: *Widget) void {
    self.ui.needs_layout = true;
    var node: ?*Widget = self;
    while (node) |widget| : (node = widget.parent) {
        widget.measured_at = 0;
        widget.earlier.at = 0;
        widget.arranged_at = 0;
    }
}

/// To change size and place. Asks for a new layout.
///
/// ```zig
/// button.widget.layout().width = .{ .fill = 1 };
/// ```
pub fn layout(self: *Widget) *layout_types.Spec {
    self.relayout();
    return &self.spec;
}

/// How much of `space` it wants, with its margin. An infinite space is normal: the parent has no size yet either.
pub fn measureIn(self: *Widget, space: Size) Error!Size {
    const spec = &self.spec;
    const margin = spec.margin.size();
    if (self.isMeasuredFor(space)) return self.measured.add(margin);
    const last = self.earlier;
    self.earlier = .{ .measured = self.measured, .space = self.measured_for, .at = self.measured_at };
    self.measured = last.measured;
    self.measured_for = last.space;
    self.measured_at = last.at;
    if (self.isMeasuredFor(space)) return self.measured.add(margin);
    self.measured_at = 0;
    self.arranged_at = 0;
    self.measured = .{};
    if (self.visibility == .collapsed) return .{};
    const box = space.sub(margin);
    const inset = self.vtable.insets(self).size();
    const width = spec.width.resolve(box.width);
    const height = spec.height.resolve(box.height);

    const outer: Size = .{ .width = width orelse box.width, .height = height orelse box.height };
    const content = (try self.vtable.measure(self, outer.min(spec.max).sub(inset))).add(inset);
    const size: Size = .{ .width = width orelse content.width, .height = height orelse content.height };
    self.measured = spec.clamp(size).min(box);
    self.measured_for = space;
    self.prepared_for = space;
    self.measured_at = self.ui.epoch;
    return self.measured.add(margin);
}

fn isMeasuredFor(self: *const Widget, space: Size) bool {
    return self.measured_at == self.ui.epoch and std.meta.eql(space, self.measured_for);
}

/// Places it in `slot`, and its children in it.
pub fn arrangeIn(self: *Widget, slot: Rect) Error!void {
    if (self.visibility == .collapsed) {
        self.bounds = .{};
        return;
    }
    if (!std.meta.eql(self.prepared_for, self.measured_for)) {
        self.measured_at = 0;
        _ = try self.measureIn(self.measured_for);
    }
    if (self.arranged_at == self.ui.epoch and std.meta.eql(slot, self.arranged_in)) return;
    self.arranged_at = 0;
    const spec = &self.spec;
    const box = slot.inset(spec.margin);
    const available = box.size();
    const size = spec.clamp(.{
        .width = if (stretches(spec.width, spec.horizontal)) available.width else self.measured.width,
        .height = if (stretches(spec.height, spec.vertical)) available.height else self.measured.height,
    });
    self.bounds = .fromSize(.{
        .x = box.min.x + spec.horizontal.offset(available.width, size.width),
        .y = box.min.y + spec.vertical.offset(available.height, size.height),
    }, size);
    try self.vtable.arrange(self, self.contentRect());
    self.arranged_in = slot;
    self.arranged_at = self.ui.epoch;
}

fn stretches(length: layout_types.Length, alignment: layout_types.Alignment) bool {
    return alignment == .stretch and switch (length) {
        .auto, .fill => true,
        .px, .percent => false,
    };
}

/// `bounds` without the padding.
pub fn contentRect(self: *const Widget) Rect {
    return self.bounds.inset(self.vtable.insets(self));
}

// State

/// A widget that no longer shows also loses the focus and the pointer.
pub fn setVisibility(self: *Widget, visibility: Visibility) void {
    if (self.visibility == visibility) return;
    self.visibility = visibility;
    if (visibility != .visible) self.ui.letGo(self);
    self.relayout();
}

/// A disabled widget and its children are dimmed and react to nothing. They still keep a click from what is behind.
pub fn setEnabled(self: *Widget, is_enabled: bool) void {
    if (self.is_enabled == is_enabled) return;
    self.is_enabled = is_enabled;
    // Also when it comes back, so that it hears that the pointer is already over it.
    self.ui.letGo(self);
    self.ui.needs_paint = true;
}

/// In the tree, and neither it nor anything above is hidden.
pub fn isShown(self: *const Widget) bool {
    var node: ?*const Widget = self;
    while (node) |widget| : (node = widget.parent) if (widget.visibility != .visible) return false;
    return self.isAttached();
}

/// In the tree, and not removed.
fn isAttached(self: *const Widget) bool {
    var root = self;
    while (root.parent) |parent| root = parent;
    return root == self.ui.content or self.ui.overlay.find(root) != null;
}

/// Neither it nor anything above is disabled.
pub fn isActive(self: *const Widget) bool {
    var node: ?*const Widget = self;
    while (node) |widget| : (node = widget.parent) if (!widget.is_enabled) return false;
    return true;
}

/// Also when the pointer is over one of its children.
pub fn isHovered(self: *const Widget) bool {
    return self.contains(self.ui.pointer.hovered);
}

/// Whether the keys go to this widget itself, not to a child.
pub fn hasFocus(self: *const Widget) bool {
    return self.ui.focus.widget == self;
}

// Painting

/// To change the look of this widget only. Asks for a new layout, because the padding may change.
pub fn style(self: *Widget) *Theme.Override {
    self.relayout();
    return &self.override;
}

/// The look of its `part` in the theme, with its own changes over it.
pub fn resolvedStyle(self: *const Widget) Theme.Style {
    return self.ui.theme.parts.get(self.part).with(self.override);
}

/// 1, or less when it is disabled.
pub fn opacity(self: *const Widget) f32 {
    return if (self.isActive()) 1 else self.ui.theme.metrics.disabled_opacity;
}

/// Paints it, then its children over it.
pub fn paintTree(self: *Widget, list: *draw.List) Error!void {
    if (self.visibility != .visible) return;
    const is_seen = !self.bounds.intersect(list.clip).isEmpty();
    if (is_seen) try self.vtable.paint(self, list) else if (self.clips_children) return;

    const outside = list.clip;
    defer list.clip = outside;
    if (self.clips_children) _ = list.clipTo(self.contentRect());
    var node = self.first_child;
    while (node) |child| : (node = child.next) try child.paintTree(list);
}

// Input

/// To this widget only. Returns whether it took the event.
pub fn send(self: *Widget, event: Event) bool {
    return self.vtable.event(self, event);
}

/// To this widget, then to each parent, until one takes it. A disabled widget takes everything and does nothing.
pub fn bubble(self: *Widget, event: Event) bool {
    if (!self.isShown()) return false;
    if (!self.isActive()) return true;
    var node: ?*Widget = self;
    while (node) |widget| {
        // Read first: the widget may remove itself.
        const parent = widget.parent;
        if (widget.send(event) or !widget.isShown()) return true;
        node = parent;
    }
    return false;
}

/// Moves the keyboard here. Only to a widget that is focusable, shown and active.
pub fn takeFocus(self: *Widget, reason: Focus.Reason) void {
    if (self.is_focusable and self.isShown() and self.isActive()) self.ui.focus.set(self, reason);
}

/// Every pointer event comes here, wherever the pointer is, until `Pointer.release` or a `pointer_cancel`.
pub fn capturePointer(self: *Widget) void {
    if (self.isShown() and self.isActive()) self.ui.pointer.capture(self);
}

/// Calls the `tick` hook on each `Ui.update`, until it returns false.
pub fn animate(self: *Widget) void {
    if (self.isAttached()) self.ui.startTicking(self);
}

// Default hooks

/// The default `measure`: as big as the largest child.
pub fn measureChildren(self: *Widget, space: Size) Error!Size {
    var largest: Size = .{};
    var node = self.first_child;
    while (node) |child| : (node = child.next) largest = largest.max(try child.measureIn(space));
    return largest;
}

fn arrangeStacked(self: *Widget, content: Rect) Error!void {
    var node = self.first_child;
    while (node) |child| : (node = child.next) try child.arrangeIn(content);
}

fn padding(self: *const Widget) geometry.Thickness {
    return self.spec.padding;
}

fn paintSurface(self: *Widget, list: *draw.List) Error!void {
    const look = self.resolvedStyle();
    const alpha = self.opacity();
    try list.rect(self.bounds, .{
        .fill = look.surface.normal.fade(alpha),
        .border = look.border.fade(alpha),
        .border_width = look.border_width,
        .radii = .all(look.radius),
    });
}

fn ignore(_: *Widget, _: Event) bool {
    return false;
}

fn isInside(self: *const Widget, point: Point) bool {
    return self.bounds.contains(point);
}

fn stop(_: *Widget, _: f32) bool {
    return false;
}
