const std = @import("std");
const zon_stuff = @import("build.zig.zon");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    b.installFile("study_timer_assets/done.mp3", "bin/study_timer_assets/done.mp3");
    b.installFile("study_timer_assets/switch.mp3", "bin/study_timer_assets/switch.mp3");

    const mod = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });

    const zaylib = b.dependency("zaylib", .{
        .target = target,
        .optimize = optimize,
    });
    mod.addImport("rl", zaylib.module("root"));

    //const glfw = b.dependency("glfw", .{
    //    .target = target,
    //    .optimize = optimize,
    //});
    mod.addIncludePath(zaylib.namedLazyPath("raylib-root").path(b, "src"));

    const exe = b.addExecutable(.{
        .name = "study_timer",
        .root_module = mod,
    });
    b.installArtifact(exe);

    const exe_check = b.addExecutable(.{
        .name = "study_timer-check",
        .root_module = mod,
    });
    const check = b.step("check", "Check if foo compiles");
    check.dependOn(&exe_check.step);

    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());
    if (b.args) |args| {
        run_cmd.addArgs(args);
    }

    const run_step = b.step("run", "Run the app");
    run_step.dependOn(&run_cmd.step);

    const exe_unit_tests = b.addTest(.{ .root_module = mod });

    const run_exe_unit_tests = b.addRunArtifact(exe_unit_tests);
    const test_step = b.step("test", "Run unit tests");
    test_step.dependOn(&run_exe_unit_tests.step);
}
