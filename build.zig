const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const midiMod = b.addModule("midi", .{
        .root_source_file = b.path("src/midi.zig"),
        .target = target,
    });

    const stenoMod = b.addModule("steno", .{
        .root_source_file = b.path("src/steno.zig"),
        .target = target,
    });

    const dictMod = b.addModule("dict", .{
        .root_source_file = b.path("src/dict.zig"),
        .target = target,
        .imports = &.{
            .{ .name = "steno", .module = stenoMod },
        },
    });

    const adapterMod = b.addModule("adapter", .{
        .root_source_file = b.path("src/adapter.zig"),
        .target = target,
        .imports = &.{
            .{ .name = "steno", .module = stenoMod },
            .{ .name = "midi", .module = midiMod },
        },
    });

    const exe = b.addExecutable(.{
        .name = "stemidi",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "midi", .module = midiMod },
                .{ .name = "steno", .module = stenoMod },
                .{ .name = "dict", .module = dictMod },
                .{ .name = "adapter", .module = adapterMod },
            },
        }),
    });

    b.installArtifact(exe);

    const run_step = b.step("run", "Run the app");

    const run_cmd = b.addRunArtifact(exe);
    run_step.dependOn(&run_cmd.step);

    run_cmd.step.dependOn(b.getInstallStep());

    if (b.args) |args| {
        run_cmd.addArgs(args);
    }

    const mod_tests = b.addTest(.{
        .root_module = stenoMod,
    });

    const run_mod_tests = b.addRunArtifact(mod_tests);

    const exe_tests = b.addTest(.{
        .root_module = exe.root_module,
    });

    const run_exe_tests = b.addRunArtifact(exe_tests);

    const test_step = b.step("test", "Run tests");
    test_step.dependOn(&run_mod_tests.step);
    test_step.dependOn(&run_exe_tests.step);
}
