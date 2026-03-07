const std = @import("std");
const stemidi = @import("stemidi");

const device = "/dev/snd/midiC3D0";

pub fn main() !void {
    var fileBuf: [3]u8 = undefined;
    var file = try std.fs.openFileAbsolute(device, .{});

    std.debug.print("Opened MIDI device at {s}. Waiting for bytes...\n", .{device});
    var message_len: usize = 0;

    while (true) {
        const n = try file.read(&fileBuf);
        std.debug.assert(n == 3);

        const data = stemidi.Message.parse(fileBuf[0..3]);
        std.debug.print("{any}\n", .{data});
    }
}
