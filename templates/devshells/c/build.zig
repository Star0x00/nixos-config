const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // C sources are compiled by zig's own clang frontend, no separate toolchain
    const mod = b.createModule(.{
        .root_source_file = null,
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    mod.addCSourceFiles(.{
        .files = &.{"src/main.c"},
        .flags = &.{ "-std=c11", "-Wall", "-Wextra" },
    });

    const exe = b.addExecutable(.{
        .name = "hello",
        .root_module = mod,
    });
    b.installArtifact(exe);

    const run_step = b.step("run", "Run the program");
    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());
    run_cmd.addPassthruArgs();
    run_step.dependOn(&run_cmd.step);
}
