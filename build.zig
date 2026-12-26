//! Steps: `zig build` (library checks and the demo), `run`, `test`, `test-leaks`, `docs`, `lint`. Module for others: `zui`.

const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // No imports: no window library and no GPU API.
    const zui = b.addModule("zui", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
        // stb_truetype allocates with malloc.
        .link_libc = true,
    });
    const options = b.addOptions();
    // Named after the package: Zig refuses two packages whose options are the same file.
    options.addOption([]const u8, "zui_version", @import("build.zig.zon").version);
    zui.addOptions("build_options", options);
    zui.addIncludePath(b.dependency("stb", .{}).path(""));
    zui.addCSourceFile(.{ .file = b.path("src/c/stb_truetype.c") });

    const demo = b.addExecutable(.{ .name = "zui", .root_module = programModule(b, zui, "src/main.zig") });
    // Zig has no libc for Android: `--libc` names the one of its NDK, and that links only dynamically.
    if (target.result.abi.isAndroid()) demo.linkage = .dynamic;
    b.installArtifact(demo);
    b.step("run", "Click through an interface without a window, and print what it would draw").dependOn(&b.addRunArtifact(demo).step);

    const test_step = b.step("test", "Run the unit tests, and interfaces driven by events");
    const test_roots = [_]*std.Build.Module{ zui, programModule(b, zui, "tests/interaction.zig") };
    for (test_roots) |root| {
        const tests = b.addTest(.{ .root_module = root });
        if (target.result.abi.isAndroid()) tests.linkage = .dynamic;
        test_step.dependOn(&b.addRunArtifact(tests).step);
        // So that cross-compiling checks all the code.
        b.getInstallStep().dependOn(&tests.step);
    }

    const docs = b.addInstallDirectory(.{
        .source_dir = b.addLibrary(.{ .name = "zui", .root_module = zui }).getEmittedDocs(),
        .install_dir = .prefix,
        .install_subdir = "docs",
    });
    b.step("docs", "Write the API documentation to zig-out/docs").dependOn(&docs.step);
    // For developers of this package. Its users do not need zlinter.
    if (b.isRoot()) if (b.lazyDependency("zlinter", .{ .optimize = .ReleaseSafe })) |zlinter| {
        const lint = b.addRunArtifact(zlinter.artifact("zlinter"));
        lint.addPassthruArgs();
        b.step("lint", "Check the code against PROJECT_STANDARDS.md (-- --fix formats it)").dependOn(&lint.step);

        const leaks_step = b.step("test-leaks", "Run the tests with each allocation failing in turn");
        for (test_roots) |root| leaks_step.dependOn(&b.addRunArtifact(b.addTest(.{
            .root_module = root,
            .test_runner = .{ .path = zlinter.namedLazyPath("leak_runner"), .mode = .simple },
        })).step);
    };
}

fn programModule(b: *std.Build, zui: *std.Build.Module, path: []const u8) *std.Build.Module {
    return b.createModule(.{
        .root_source_file = b.path(path),
        .target = zui.resolved_target,
        .optimize = zui.optimize,
        .imports = &.{.{ .name = "zui", .module = zui }},
    });
}
