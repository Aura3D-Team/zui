const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // The library module consumers import as `@import("zui")`. It has no imports: no window library and no GPU API.
    const mod = b.addModule("zui", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
    });

    // Scratch executable for trying the library while it grows.
    const exe = b.addExecutable(.{
        .name = "zui",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{.{ .name = "zui", .module = mod }},
        }),
    });
    b.installArtifact(exe);
    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());
    run_cmd.addPassthruArgs();
    b.step("run", "Run the scratch executable").dependOn(&run_cmd.step);

    b.step("test", "Run the unit tests").dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = mod })).step);
}
