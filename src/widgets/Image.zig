//! Shows a texture of the app, which loads and owns it.

const Image = @This();

const draw = @import("../draw.zig");
const geometry = @import("../geometry.zig");
const Ui = @import("../Ui.zig");
const Widget = @import("../Widget.zig");
const Rect = geometry.Rect;
const Size = geometry.Size;

widget: Widget,
options: Options,

/// What it shows, and how.
pub const Options = struct {
    /// Must live as long as the widget shows it. Null shows nothing.
    texture: ?draw.List.Image = null,
    /// In logical pixels.
    size: Size = .{},
    fit: Fit = .contain,
    tint: draw.List.Tint = .{},
    /// What it shows, for a screen reader. Not copied.
    name: []const u8 = "",
};

/// How the image fills the widget when their shapes differ.
pub const Fit = enum {
    /// All of it, as large as fits.
    contain,
    /// All of the space, cutting off what is too much.
    cover,
    /// All of it in all of the space, distorted.
    stretch,
    /// At its own size.
    none,
};

pub fn init(self: *Image, ui: *Ui, options: Options) Widget.Error!void {
    self.* = .{ .widget = .init(Image, ui), .options = options };
    self.widget.role = .image;
    self.widget.name = options.name;
}

/// To change the options. Asks for a new layout.
pub fn edit(self: *Image) *Options {
    self.widget.relayout();
    return &self.options;
}

pub fn measure(self: *Image, _: Size) Widget.Error!Size {
    return self.options.size;
}

pub fn paint(self: *Image, list: *draw.List) Widget.Error!void {
    const texture = self.options.texture orelse return;
    const own = self.options.size;
    const content = self.widget.contentRect();
    if (own.width <= 0 or own.height <= 0 or content.isEmpty()) return;
    const across = content.size().width / own.width;
    const down = content.size().height / own.height;
    const bounds: Rect = switch (self.options.fit) {
        .contain => content.centered(own.scale(@min(across, down))),
        .cover => content.centered(own.scale(@max(across, down))),
        .stretch => content,
        .none => content.centered(own),
    };
    var tint = self.options.tint;
    tint.color = tint.color.fade(self.widget.opacity());
    const outside = list.clipTo(content);
    defer list.clip = outside;
    try list.image(texture, bounds, tint);
}
