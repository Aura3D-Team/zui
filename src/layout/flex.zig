//! How a row or a column shares its length between children. Numbers in, numbers out: it knows no widgets.

const std = @import("std");

/// One child, along the axis that is shared.
pub const Item = struct {
    /// What the content needs.
    base: f32 = 0,
    /// The share of what is left over. 0 stays at `base`.
    weight: f32 = 0,
    min: f32 = 0,
    max: f32 = std.math.inf(f32),
    /// The answer, from `distribute`.
    length: f32 = 0,
    is_settled: bool = false,
};

/// Sets every `length`. The gaps are already taken out of `available`. An item that its share would push past `min` or
/// `max` stays there, and the others share the rest again:
/// https://www.w3.org/TR/css-flexbox-1/#resolve-flexible-lengths
pub fn distribute(items: []Item, available: f32) void {
    var left = available;
    var weight: f32 = 0;
    for (items) |*item| {
        item.is_settled = item.weight <= 0;
        if (item.is_settled) {
            item.length = item.base;
            left -= item.base;
        } else weight += item.weight;
    }

    while (weight > 0) {
        const share = @max(0, left) / weight;
        // When the corrections add up to more space, only those at `min` may settle now, and the other way around.
        var correction: f32 = 0;
        for (items) |*item| if (!item.is_settled) {
            item.length = @max(item.min, @min(item.max, share * item.weight));
            correction += item.length - share * item.weight;
        };
        var has_settled = false;
        for (items) |*item| if (!item.is_settled) {
            const change = item.length - share * item.weight;
            if (change == 0 or change * correction < 0) continue;
            item.is_settled = true;
            has_settled = true;
            left -= item.length;
            weight -= item.weight;
        };
        if (!has_settled) return;
    }
}

/// All of them together, with a gap between each two.
pub fn total(items: []const Item, comptime field: enum { base, length }, gap: f32) f32 {
    var sum: f32 = gaps(items.len, gap);
    for (items) |item| sum += @field(item, @tagName(field));
    return sum;
}

/// What the gaps between `count` items take.
pub fn gaps(count: usize, gap: f32) f32 {
    return gap * @as(f32, @floatFromInt(count -| 1));
}
