const std = @import("std");
const stemidi = @import("stemidi");
const chords = @import("chords");
const MidiAdapter = @import("adapter");

const device = "/dev/snd/midiC0D0";

pub fn main() !void {
    var fileBuf: [3]u8 = undefined;
    var file = try std.fs.openFileAbsolute(device, .{});

    var engine = chords.ChordEngine.init();
    var adapter = MidiAdapter.init(62);
    std.debug.print("Opened MIDI device at {s}. Waiting for bytes...\n", .{device});

    while (true) {
        const n = try file.read(&fileBuf);
        std.debug.assert(n == 3);

        const data = stemidi.Message.parse(fileBuf[0..3]);
        switch (data) {
            .note_on => |value| {
                if (adapter.noteToKey(value.note)) |key| {
                    engine.onPress(key);
                }
            },
            .note_off => |value| {
                if (adapter.noteToKey(value.note)) |key| {
                    if (engine.onRelease(key)) |chord| {
                        std.debug.print("\x1B[0KCHORD: {f}\n", .{chord});
                    }
                }
            },
            else => {},
        }
        std.debug.print("------\x1B[0K\n{f}\x1B[2F", .{engine});
    }
}
