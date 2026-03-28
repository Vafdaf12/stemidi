const std = @import("std");

const midi = @import("midi");
const steno = @import("steno");
const dict = @import("dict");
const adapter = @import("adapter");

const jsonPath = "./assets/main.json";

const ESC = "\x1b[";

pub fn main() !void {
    var arena = std.heap.DebugAllocator(.{ .enable_memory_limit = true }).init;
    defer std.debug.assert(arena.deinit() == .ok);
    const allocator = arena.allocator();

    std.debug.print("Reading dictionary from {s}.\n", .{jsonPath});

    const start = try std.time.Instant.now();
    var dictionary = try dict.Dictionary.fromJson(jsonPath, allocator);
    defer dictionary.deinit();
    const delta = (try std.time.Instant.now()).since(start);

    std.debug.print("Loaded in {d}ms\n", .{delta / 1000 / 1000});
    std.debug.print("Dictionary size: {B}\n", .{arena.total_requested_bytes});

    //const device_path = "/dev/snd/midiC3D0";
    //const io = try adapter.MidiAdapter.init(64, "/dev/snd/midiC3D0");
    const device_path = "/dev/input/event4";
    const io = try adapter.KeyboardAdapter.init(device_path);

    defer io.deinit();
    var engine = steno.ChordEngine.init();

    var stack = std.ArrayListUnmanaged(usize).empty;
    defer stack.deinit(allocator);

    std.debug.print("Accepting input events from {s}\n", .{device_path});
    while (true) {
        switch (try io.readEvent()) {
            .pressed => |key| engine.onPress(key),
            .released => |key| engine.onRelease(key),
        }

        const state: dict.StateId = @intCast(stack.getLastOrNull() orelse 0);
        if (engine.takeChord()) |chord| {
            const isBackspace = chord.pressedCount() == 1 and chord.isPressed(.backspace);
            if (isBackspace) {
                _ = stack.pop();
                std.debug.print(ESC ++ "1F" ++ ESC ++ "0J", .{});
            } else if (dictionary.readStroke(chord, state)) |next| {
                std.debug.print("[{d}] {f} -> [{d}]", .{ state, chord, next });
                if (dictionary.expandState(next)) |str| {
                    std.debug.print(" \"{s}\"\n", .{str});
                } else {
                    std.debug.print("\n", .{});
                }

                try stack.append(allocator, next);
            } else {
                if (dictionary.expandState(state)) |expand| {
                    std.debug.print(
                        ESC ++ "{d}F" ++ ESC ++ "0JCOMMIT \"{s}\"\n",
                        .{ stack.items.len, expand },
                    );
                }

                stack.clearRetainingCapacity();
                if (dictionary.readStroke(chord, 0)) |next| {
                    std.debug.print("[{d}] {f} -> [{d}]", .{ state, chord, next });
                    if (dictionary.expandState(next)) |str| {
                        std.debug.print(" \"{s}\"\n", .{str});
                    } else {
                        std.debug.print("\n", .{});
                    }
                    try stack.append(allocator, next);
                } else {
                    std.debug.print("[{d}] {f} -> BAD STROKE\n", .{ 0, chord });
                }
            }
        }
        std.debug.print(ESC ++ "0K------\n{f}" ++ ESC ++ "2F", .{engine});
        //std.debug.print("\r------\x1B[0K\n{f}\x1B[2F", .{engine});
    }
}
