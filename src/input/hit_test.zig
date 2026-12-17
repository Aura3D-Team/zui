//! Which widget is under a point?

const Widget = @import("../Widget.zig");
const Point = @import("../geometry.zig").Point;

/// The deepest widget in `root` that the pointer touches at `point`. A disabled one counts: it blocks what is behind.
pub fn pick(root: *Widget, point: Point) ?*Widget {
    if (root.visibility != .visible) return null;
    const own: ?*Widget = if (root.vtable.hits(root, point)) root else null;
    if (root.clips_children and !root.contentRect().contains(point)) return own;

    // From the last child to the first, because the last one painted is on top.
    var node = root.last_child;
    while (node) |child| : (node = child.previous) if (pick(child, point)) |hit| return hit;
    return own;
}
