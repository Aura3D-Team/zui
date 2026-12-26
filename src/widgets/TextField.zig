//! Edits one line of text: selection with the mouse and the keyboard, words, clipboard, undo.

const TextField = @This();

const std = @import("std");
const draw = @import("../draw.zig");
const event_types = @import("../event.zig");
const geometry = @import("../geometry.zig");
const Control = @import("Control.zig");
const Signal = @import("../signal.zig").Signal;
const text_types = @import("../text.zig");
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");
const Rect = geometry.Rect;

widget: Widget,
control: Control = .{},
/// The text and the selection. Change the text through `setText`.
edit: text_types.Edit,
options: Options,
/// After every change by the user, or `setText`.
changed: Signal(void),
/// Enter was pressed.
submitted: Signal(void),
/// How far the text is moved to the left, so that the caret shows.
scroll: f32 = 0,
/// Since the caret last moved. It blinks with it.
blink_seconds: f32 = 0,

/// What it starts with, and what it accepts.
pub const Options = struct {
    text: []const u8 = "",
    /// Shown while there is no text. Not copied.
    placeholder: []const u8 = "",
    max_bytes: usize = 1024,
    is_read_only: bool = false,
    /// Shows stars, and keeps the text from the clipboard.
    is_password: bool = false,
    /// What a screen reader says. Not copied.
    name: []const u8 = "",
};

pub fn init(self: *TextField, ui: *Ui, options: Options) Widget.Error!void {
    self.* = .{
        .widget = .init(TextField, ui),
        .edit = .{ .allocator = ui.allocator, .max_bytes = options.max_bytes },
        .options = options,
        .changed = .init(ui.allocator),
        .submitted = .init(ui.allocator),
    };
    self.widget.part = .text_field;
    self.widget.role = .text_field;
    self.widget.name = options.name;
    Control.prepare(&self.widget);
    self.widget.cursor = .text;
    errdefer self.edit.deinit();
    try self.edit.set(options.text);
}

pub fn deinit(self: *TextField) void {
    self.edit.deinit();
    self.changed.deinit();
    self.submitted.deinit();
}

/// Valid until the next change.
pub fn text(self: *const TextField) []const u8 {
    return self.edit.bytes.items;
}

/// Copies `bytes`, and forgets the undo history.
pub fn setText(self: *TextField, bytes: []const u8) Widget.Error!void {
    if (std.mem.eql(u8, bytes, self.text())) return;
    try self.edit.set(bytes);
    self.caretMoved();
    self.changed.emit({});
}

pub fn insets(self: *const TextField) geometry.Thickness {
    return Control.insets(&self.widget);
}

pub fn measure(self: *TextField, _: geometry.Size) Widget.Error!geometry.Size {
    const row = Control.rowHeight(&self.widget);
    return .{ .width = 6 * row, .height = row };
}

pub fn event(self: *TextField, what: Widget.Event) bool {
    switch (what) {
        .key_down => |press| return self.key(press) catch true,
        .text => |typed| {
            if (self.options.is_read_only) return false;
            self.finish(self.edit.insert(typed, true) catch false);
            return true;
        },
        .pointer_move => |at| {
            if (!self.control.is_pressed or self.edit.last == .other) return false;
            // The hand hardly ever rests while it double clicks: the word stays selected.
            if (self.widget.ui.pointer.press.click_count > 1) return true;
            self.edit.select(self.edit.anchor, self.byteAt(at.position) catch return true);
            self.caretMoved();
            return true;
        },
        else => {},
    }
    if (self.control.event(&self.widget, what) == .ignored) return false;
    switch (what) {
        .pointer_down => |at| {
            const byte = self.byteAt(at.position) catch return true;
            switch (at.click_count) {
                1 => self.edit.select(if (at.modifiers.shift) self.edit.anchor else byte, byte),
                2 => self.edit.selectWord(byte),
                else => self.edit.select(0, @intCast(self.text().len)),
            }
            self.caretMoved();
        },
        .focus_in => |reason| {
            if (reason == .keyboard) self.edit.select(0, @intCast(self.text().len));
            self.caretMoved();
        },
        .focus_out => self.widget.caret = null,
        else => {},
    }
    return true;
}

fn key(self: *TextField, press: event_types.KeyPress) Widget.Error!bool {
    const edit = &self.edit;
    const modifiers = press.modifiers;
    const is_command = modifiers.ctrl or modifiers.super;
    const unit: text_types.Edit.Unit = if (is_command) .word else .character;
    // The character comes as text.
    if (!is_command and !modifiers.alt and typesCharacter(press.key)) return true;
    switch (press.key) {
        .left => edit.move(.back, unit, modifiers.shift),
        .right => edit.move(.forward, unit, modifiers.shift),
        .home => edit.move(.back, .line, modifiers.shift),
        .end => edit.move(.forward, .line, modifiers.shift),
        .backspace, .delete => if (!self.options.is_read_only) {
            self.finish(try edit.delete(if (press.key == .backspace) .back else .forward, unit));
        },
        .enter, .keypad_enter => self.submitted.emit({}),
        .a => if (is_command) edit.select(0, @intCast(edit.bytes.items.len)) else return false,
        .c, .x, .v => {
            if (!is_command) return false;
            const clipboard = self.widget.ui.clipboard orelse return true;
            if (press.key == .v) {
                if (self.options.is_read_only) return true;
                const pasted = clipboard.read(clipboard.context, edit.allocator) orelse return true;
                defer edit.allocator.free(pasted);
                self.finish(try edit.insert(pasted, false));
            } else if (edit.caret != edit.anchor and !self.options.is_password) {
                clipboard.write(clipboard.context, edit.selected());
                if (press.key == .x and !self.options.is_read_only) self.finish(try edit.insert("", false));
            }
        },
        .z, .y => {
            if (!is_command or self.options.is_read_only) return is_command;
            self.finish(if (press.key == .y or modifiers.shift) try edit.redo() else try edit.undo());
        },
        else => return false,
    }
    self.caretMoved();
    return true;
}

/// `unknown` may be a letter of another keyboard layout.
fn typesCharacter(which: event_types.Key) bool {
    const place = @backingInt(which);
    for ([_][2]event_types.Key{
        .{ .unknown, .digit_9 }, .{ .space, .space }, .{ .minus, .slash }, .{ .keypad_0, .keypad_add },
    }) |range| if (place >= @backingInt(range[0]) and place <= @backingInt(range[1])) return true;
    return false;
}

fn finish(self: *TextField, is_changed: bool) void {
    if (!is_changed) return;
    self.caretMoved();
    self.changed.emit({});
}

fn caretMoved(self: *TextField) void {
    self.blink_seconds = 0;
    self.widget.ui.needs_paint = true;
    if (self.widget.hasFocus()) self.widget.animate();
}

/// Moves on while it has the focus, for the caret to blink.
pub fn tick(self: *TextField, delta_seconds: f32) bool {
    const is_hovering = self.control.hover.isRunning() and self.control.tick(&self.widget, delta_seconds);
    const was_shown = self.showsCaret();
    self.blink_seconds += delta_seconds;
    if (self.showsCaret() != was_shown) self.widget.ui.needs_paint = true;
    return is_hovering or self.widget.hasFocus();
}

/// Half of the time.
fn showsCaret(self: *const TextField) bool {
    return @mod(self.blink_seconds, 1) < 0.5;
}

pub fn paint(self: *TextField, list: *draw.List) Widget.Error!void {
    const widget = &self.widget;
    const style = widget.resolvedStyle();
    const alpha = widget.opacity();
    const has_focus = widget.hasFocus();
    const surface = style.surface;
    try list.rect(widget.bounds, .{
        .fill = surface.normal.mix(surface.hovered, self.control.hover.value).fade(alpha),
        .border = (if (has_focus) style.accent else style.border).fade(alpha),
        .border_width = style.border_width,
        .radii = .all(style.radius),
    });

    const content = widget.contentRect();
    const outside = list.clipTo(content);
    defer list.clip = outside;
    var paragraph = try self.shape(if (self.text().len == 0) self.options.placeholder else null);
    defer paragraph.deinit();
    const from, const to = self.edit.selection();
    const caret = paragraph.caret(if (self.text().len == 0) 0 else self.shown(self.edit.caret));

    // As little as shows the caret, and no gap at the end.
    const width = content.size().width;
    self.scroll = @max(caret.min.x + 1 - width, @min(self.scroll, caret.min.x));
    self.scroll = @max(0, @min(self.scroll, paragraph.size.width + 1 - width));
    const origin: geometry.Point = .{ .x = content.min.x - self.scroll, .y = content.center().y - paragraph.line_height / 2 };
    if (has_focus) if (paragraph.selectionOn(paragraph.lines.items[0], self.shown(from), self.shown(to))) |area| {
        try list.rect(.{ .min = area.min.add(origin), .max = area.max.add(origin) }, .{ .fill = style.accent.fade(0.5) });
    };
    try list.text(&paragraph, origin, style.text.fade(alpha * @as(f32, if (self.text().len == 0) 0.5 else 1)));
    if (!has_focus or self.options.is_read_only) return;
    const place: Rect = .{ .min = caret.min.add(origin), .max = caret.max.add(origin).add(.{ .x = 1 }) };
    widget.caret = place;
    if (self.showsCaret()) try list.rect(place, .{ .fill = style.text });
}

/// The text as it shows, or something else in its place.
fn shape(self: *const TextField, instead: ?[]const u8) Widget.Error!text_types.Paragraph {
    const ui = self.widget.ui;
    const bytes = self.text();
    const stars = if (self.options.is_password and instead == null) try ui.allocator.alloc(u8, self.shown(@intCast(bytes.len))) else null;
    defer if (stars) |memory| ui.allocator.free(memory);
    if (stars) |memory| @memset(memory, '*');
    return .init(ui.allocator, instead orelse stars orelse bytes, .{ .font = ui.font, .size = ui.theme.metrics.font_size, .scale = ui.scale });
}

/// Where a byte of the text is in what shows: a star is one byte, whatever character it hides.
fn shown(self: *const TextField, byte: u32) u32 {
    if (!self.options.is_password) return byte;
    return @intCast(std.unicode.utf8CountCodepoints(self.text()[0..byte]) catch byte);
}

fn byteAt(self: *const TextField, point: geometry.Point) Widget.Error!u32 {
    var paragraph = try self.shape(null);
    defer paragraph.deinit();
    const found = paragraph.byteAt(.{ .x = point.x - self.widget.contentRect().min.x + self.scroll });
    if (!self.options.is_password) return found;
    var byte: u32 = 0;
    while (self.shown(byte) < found) byte += std.unicode.utf8ByteSequenceLength(self.text()[byte]) catch 1;
    return byte;
}
