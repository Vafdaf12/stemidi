const std = @import("std");

const midi = @import("midi");
const steno = @import("steno");

const device = "/dev/snd/midiC0D0";

pub fn main() !void {
    var fileBuf: [3]u8 = undefined;
    var file = try std.fs.openFileAbsolute(device, .{});

    var engine = steno.ChordEngine.init();
    var adapter = MidiAdapter.init(62);
    std.debug.print("Opened MIDI device at {s}. Waiting for bytes...\n", .{device});

    while (true) {
        const n = try file.read(&fileBuf);
        std.debug.assert(n == 3);

        const data = midi.Message.parse(fileBuf[0..3]);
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

const MidiAdapter = struct {
    const Self = @This();
    const mappingLeft = [_]steno.Key{ .backspace, .num_mod, .o, .a, .h, .r_left, .p_left, .w, .t_left, .k, .s_left, .s_left };
    const mappingRight = [_]steno.Key{ .backspace, .num_mod, .e, .u, .f, .r_right, .p_right, .b, .l, .g, .s_right, .t_right, .z, .d };

    root: u8,

    pub fn init(root: u8) @This() {
        return .{ .root = root };
    }

    pub fn noteToKey(self: Self, note: u8) ?steno.Key {
        const isLeftHand = note < self.root;
        const relative = if (isLeftHand) self.root - note else note - self.root;
        if (isLeftHand) {
            return if (relative >= mappingLeft.len) null else mappingLeft[relative];
        } else {
            return if (relative >= mappingRight.len) null else mappingRight[relative];
        }
    }
};
