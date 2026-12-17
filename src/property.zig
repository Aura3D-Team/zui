//! `Property(T)`: a value that tells others when it changes.

const std = @import("std");
const signal = @import("signal.zig");

/// For plain values. Text needs an owner for its bytes, so a slice does not fit here.
pub fn Property(comptime T: type) type {
    if (@typeInfo(T) == .pointer) @compileError("a property holds a plain value, not " ++ @typeName(T));
    return struct {
        value: T,
        /// Called with the new value. It may read and set the property.
        changed: signal.Signal(T),

        const Self = @This();

        pub fn init(allocator: std.mem.Allocator, value: T) Self {
            return .{ .value = value, .changed = .init(allocator) };
        }

        pub fn deinit(self: *Self) void {
            self.changed.deinit();
        }

        /// Tells nobody when `value` is what it already was. That also ends the loop of two properties that follow each
        /// other.
        pub fn set(self: *Self, value: T) void {
            if (std.meta.eql(self.value, value)) return;
            self.value = value;
            self.changed.emit(value);
        }

        /// Takes the value of `source`, now and after each change, until `source.changed.disconnect`.
        pub fn bind(self: *Self, source: *Self) std.mem.Allocator.Error!signal.Connection {
            const connection = try source.changed.connect(self, set);
            self.set(source.value);
            return connection;
        }
    };
}
