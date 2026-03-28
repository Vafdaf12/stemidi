const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const debug = b.option(
        bool,
        "debug",
        "Enables a keyboard adapter for running without a MIDI device. (requires libc)",
    ) orelse false;

    const options = b.addOptions();
    options.addOption(bool, "debug", debug);
    const options_mod = options.createModule();

    const midi_mod = b.addModule("midi", .{
        .root_source_file = b.path("src/midi.zig"),
        .target = target,
    });

    const steno_mod = b.addModule("steno", .{
        .root_source_file = b.path("src/steno.zig"),
        .target = target,
    });

    const dict_mod = b.addModule("dict", .{
        .root_source_file = b.path("src/dict.zig"),
        .target = target,
        .imports = &.{
            .{ .name = "steno", .module = steno_mod },
        },
    });

    const adapter_mod = b.addModule("adapter", .{
        .root_source_file = b.path("src/adapter.zig"),
        .target = target,
        .link_libc = debug,
        .imports = &.{
            .{ .name = "steno", .module = steno_mod },
            .{ .name = "midi", .module = midi_mod },
            .{ .name = "config", .module = options_mod },
        },
    });

    const exe = b.addExecutable(.{
        .name = "stemidi",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "midi", .module = midi_mod },
                .{ .name = "steno", .module = steno_mod },
                .{ .name = "dict", .module = dict_mod },
                .{ .name = "adapter", .module = adapter_mod },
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
        .root_module = steno_mod,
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
