//! A Zig package with one module and one build option.

const std = @import("std");

/// Exposes the module `shout`, whose greeting depends on `-Dexclaim`.
pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const exclaim = b.option(bool, "exclaim", "End the greeting with an exclamation mark") orelse false;
    const options = b.addOptions();
    options.addOption(bool, "exclaim", exclaim);
    const mod = b.addModule("shout", .{
        .root_source_file = b.path("shout.zig"),
        .target = target,
        .optimize = optimize,
    });
    mod.addOptions("options", options);
}
