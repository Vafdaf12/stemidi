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
        for (fileBuf[0..n]) |byte| {
            if (byte > 0x7f) {
                if (message_len > 0) {
                    std.debug.print("\x1b[{d}A\x1b[0J", .{message_len});
                }
                std.debug.print("\x1b[42;30m STAT \x1b[49;39m 0x{x} {any}\n", .{
                    byte,
                    @as(stemidi.Status, @bitCast(byte)),
                });
                message_len = 1;
            } else {
                std.debug.print("\x1b[43;30m DATA \x1b[49;39m 0x{x} {d}\n", .{ byte, byte });
                message_len += 1;
            }
        }
    }
}
