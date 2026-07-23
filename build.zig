const std = @import("std");

pub fn build(b: *std.Build) void {
    const exe = b.addExecutable(.{ .name = "falling_sand", .root_module = b.createModule(.{ .root_source_file = b.path("src/main.zig"), .target = b.graph.host }) });

    b.installArtifact(exe);

    const run_arti = b.addRunArtifact(exe);
    const step = b.step("run", "Run the executable");
    step.dependOn(&run_arti.step);

    const sdl3_dep = b.dependency("sdl3", .{ .optimize = .ReleaseFast });
    exe.root_module.addImport("sdl3", sdl3_dep.module("sdl3"));
}
