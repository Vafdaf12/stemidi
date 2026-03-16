const std = @import("std");
const stemidi = @import("stemidi");
const chords = @import("chords");

const device = "/dev/snd/midiC0D0";

pub fn main() !void {
    var fileBuf: [3]u8 = undefined;
    var file = try std.fs.openFileAbsolute(device, .{});

    var engine = chords.ChordEngine.init();
    engine.onPress(.a);
    engine.onPress(.backspace);
    _ = engine.onRelease(.backspace);

    std.debug.print("{f}\n", .{engine});
    std.debug.print("Opened MIDI device at {s}. Waiting for bytes...\n", .{device});

    while (true) {
        const n = try file.read(&fileBuf);
        std.debug.assert(n == 3);

        const data = stemidi.Message.parse(fileBuf[0..3]);
        std.debug.print("{any}\n", .{data});
    }
}
