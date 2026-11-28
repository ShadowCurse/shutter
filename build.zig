const std = @import("std");

pub fn build(b: *std.Build) void {
  const target   = b.standardTargetOptions(.{});
  const optimize = b.standardOptimizeOption(.{});

  const exe_mod = b.createModule(.{
    .root_source_file = b.path("src/main.zig"),
    .target           = target,
    .optimize         = optimize,
    .imports          = &.{},
  });

  const exe = b.addExecutable(.{
    .name        = "shutter",
    .root_module = exe_mod,
  });
  b.installArtifact(exe);
  const run_cmd = b.addRunArtifact(exe);
  run_cmd.step.dependOn(b.getInstallStep());
  const run_step = b.step("run", "Run the app");
  run_step.dependOn(&run_cmd.step);

  const gen_wayland = b.addExecutable(.{
    .name = "gen_wayland",
    .root_module = b.createModule(.{
      .root_source_file = b.path("src/gen_wayland.zig"),
      .target = target,
      .optimize = optimize,
    }),
  });
  b.installArtifact(gen_wayland);

  const gen_wayland_run = b.addRunArtifact(gen_wayland);
  gen_wayland_run.setCwd(b.path("."));
  gen_wayland_run.addArgs(&.{
    "--output",
    "src/wayland.zig",
    // The rest are inputs.
    "thirdparty/wayland.xml",
    "thirdparty/xdg-shell.xml",
    "thirdparty/viewporter.xml",
    "thirdparty/presentation-time.xml",
    "thirdparty/linux-dmabuf-v1.xml",
    "thirdparty/tablet-v2.xml",
    "thirdparty/linux-drm-syncobj-v1.xml",
  });
  const gen_wayland_step = b.step("gen_wayland", "Generate src/wayland.zig from thirdparty/*.xml");
  gen_wayland_step.dependOn(&gen_wayland_run.step);

  // Usage:
  // const shutter  = b.dependency("shutter", .{ .target = target, .optimize = optimize });
  // const gen_wayland_run = b.addRunArtifact(shutter.artifact("gen_wayland"));
  // gen_wayland_run.setCwd(b.path("."));
  // gen_wayland_run.addArgs(&.{
  //   ...
  // });
  _ = b.addModule("shutter", .{});

  const test_step = b.step("test", "Run unit tests");
  for ([_][]const u8{ "src/wayland_test.zig", "src/gen_wayland.zig", "src/args_parser.zig" }) |path| {
    const tests = b.addTest(.{
      .root_module = b.createModule(.{
        .root_source_file = b.path(path),
        .target = target,
        .optimize = optimize,
      }),
    });
    test_step.dependOn(&b.addRunArtifact(tests).step);
  }
}
