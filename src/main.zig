const std = @import("std");

const midi = @import("midi");
const steno = @import("steno");
const dict = @import("dict");
const adapter = @import("adapter");

const jsonPath = "./assets/main.json";

pub fn main() !void {
    var arena = std.heap.DebugAllocator(.{}).init;
    defer std.debug.assert(arena.deinit() == .ok);
    const allocator = arena.allocator();

    std.debug.print("Reading dictionary from {s}.\n", .{jsonPath});

    const start = try std.time.Instant.now();
    var dictionary = try dict.Dictionary.fromJson(jsonPath, allocator);
    const delta = (try std.time.Instant.now()).since(start);

    defer dictionary.deinit();

    std.debug.print("Done. Took {d}ms\n", .{delta / 1000 / 1000});

    //const device_path = "/dev/snd/midiC3D0";
    //const io = try adapter.MidiAdapter.init(64, "/dev/snd/midiC3D0");
    const device_path = "/dev/input/event4";
    const io = try adapter.KeyboardAdapter.init(device_path);

    defer io.deinit();
    var engine = steno.ChordEngine.init();

    std.debug.print("Accepting input events from {s}\n", .{device_path});
    while (true) {
        switch (try io.readEvent()) {
            .pressed => |key| engine.onPress(key),
            .released => |key| {
                if (engine.onRelease(key)) |chord| {
                    if (chord.pressedCount() == 1 and chord.isPressed(.backspace)) {
                        std.debug.print("\x1B[1A\x1B[0J", .{});
                    } else {
                        const word = "TODO"; // dictionary.map.get(chord) orelse "NONE";
                        std.debug.print("\x1B[0K{f} -> {s}\n", .{ chord, word });
                    }
                }
            },
        }
        std.debug.print("------\x1B[0K\n{f}\x1B[2F", .{engine});
    }
}
