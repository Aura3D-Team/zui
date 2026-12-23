//! `Signal(Args)`: one sender, many listeners. `button.clicked` is a `Signal(void)`.

const std = @import("std");
const Allocator = std.mem.Allocator;

/// Names a listener, to take it off again.
pub const Connection = enum(u64) { none = 0, _ };

/// A function and the pointer it works on. Zig has no closures, and this is what stands in for one.
pub fn Listener(comptime Args: type) type {
    return struct {
        context: *anyopaque,
        function: *const fn (*anyopaque, Args) void,

        const Self = @This();

        /// `context` is a pointer. `callback` takes it, and `Args` after it unless that is `void`.
        pub fn init(context: anytype, comptime callback: Callback(@TypeOf(context))) Self {
            const Context = @TypeOf(context);
            return .{ .context = @ptrCast(context), .function = struct {
                fn call(erased: *anyopaque, args: Args) void {
                    const typed: Context = @ptrCast(@alignCast(erased));
                    if (Args == void) callback(typed) else callback(typed, args);
                }
            }.call };
        }

        /// The type of the function for a context of this type.
        pub fn Callback(comptime Context: type) type {
            return if (Args == void) fn (Context) void else fn (Context, Args) void;
        }

        /// Runs the callback with its context.
        pub fn call(self: Self, args: Args) void {
            self.function(self.context, args);
        }
    };
}

/// A listener may connect, disconnect, or remove the widget that owns the signal, all while it is being called.
pub fn Signal(comptime Args: type) type {
    return struct {
        allocator: Allocator,
        entries: std.ArrayList(Entry) = .empty,
        next_connection: u64 = 1,
        /// How many `emit` calls are running. Entries only leave the list at 0.
        depth: u32 = 0,

        const Self = @This();
        const Entry = struct { connection: Connection, listener: Listener(Args) };

        pub fn init(allocator: Allocator) Self {
            return .{ .allocator = allocator };
        }

        pub fn deinit(self: *Self) void {
            self.entries.deinit(self.allocator);
        }

        /// `callback` is called with `context`, which has to live until `disconnect` or the end of the signal.
        ///
        /// ```zig
        /// _ = try button.clicked.connect(&app, App.launch); // fn launch(app: *App) void
        /// ```
        pub fn connect(
            self: *Self,
            context: anytype,
            comptime callback: Listener(Args).Callback(@TypeOf(context)),
        ) Allocator.Error!Connection {
            const connection: Connection = @fromBackingInt(self.next_connection);
            const entry: Entry = .{ .connection = connection, .listener = .init(context, callback) };
            try self.entries.append(self.allocator, entry);
            self.next_connection += 1;
            return connection;
        }

        /// Does nothing the second time.
        pub fn disconnect(self: *Self, connection: Connection) void {
            for (self.entries.items) |*entry| {
                if (entry.connection == connection) entry.connection = .none;
            }
            if (self.depth == 0) self.sweep();
        }

        /// Calls the listeners in the order they came. One added meanwhile waits for the next time.
        pub fn emit(self: *Self, args: Args) void {
            self.depth += 1;
            for (0..self.entries.items.len) |i| {
                const entry = self.entries.items[i];
                if (entry.connection != .none) entry.listener.call(args);
            }
            self.depth -= 1;
            if (self.depth == 0) self.sweep();
        }

        fn sweep(self: *Self) void {
            var kept: usize = 0;
            for (self.entries.items) |entry| if (entry.connection != .none) {
                self.entries.items[kept] = entry;
                kept += 1;
            };
            self.entries.shrinkRetainingCapacity(kept);
        }
    };
}
