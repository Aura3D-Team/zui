//! Values that move over time.

const std = @import("std");

/// Goes from one value to another in a fixed time, fast at first. A new target in the middle starts from where it is.
pub const Transition = struct {
    value: f32 = 0,
    from: f32 = 0,
    target: f32 = 0,
    elapsed: f32 = 0,
    /// 0 while it stands still.
    duration: f32 = 0,

    /// With 0 seconds it is there at once.
    pub fn start(self: *Transition, target: f32, seconds: f32) void {
        if (target == self.target and self.isRunning()) return;
        self.* = .{ .value = self.value, .from = self.value, .target = target, .duration = seconds };
        if (seconds <= 0) self.* = .{ .value = target, .target = target };
    }

    /// Whether it still has to move after this.
    pub fn tick(self: *Transition, delta_seconds: f32) bool {
        if (!self.isRunning()) return false;
        self.elapsed += delta_seconds;
        if (self.elapsed >= self.duration) {
            self.* = .{ .value = self.target, .target = self.target };
            return false;
        }
        const left = 1 - self.elapsed / self.duration;
        self.value = std.math.lerp(self.target, self.from, left * left * left);
        return true;
    }

    /// Whether `tick` still has something to move.
    pub fn isRunning(self: *const Transition) bool {
        return self.duration > 0;
    }
};
