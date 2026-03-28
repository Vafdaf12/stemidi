const std = @import("std");
const steno = @import("steno");
const midi = @import("midi");

pub const Event = union(enum) {
    pressed: steno.Key,
    released: steno.Key,
};

pub const MidiAdapter = struct {
    const Self = @This();

    /// Defaults to the D above middle C
    const default_root_key = 62;
    const mapping_left = [_]steno.Key{ .backspace, .num_mod, .o, .a, .h, .r_left, .p_left, .w, .t_left, .k, .s_left, .s_left };
    const mapping_right = [_]steno.Key{ .backspace, .num_mod, .e, .u, .f, .r_right, .p_right, .b, .l, .g, .s_right, .t_right, .z, .d };

    root: u8,
    device: std.fs.File,

    pub fn init(root: u8, device_path: []const u8) !Self {
        const device = try std.fs.openFileAbsolute(device_path, .{});
        std.debug.print("Opened MIDI device at {s}. Waiting for bytes...\n", .{device_path});
        return .{ .root = root, .device = device };
    }

    pub fn deinit(self: *Self) void {
        self.device.close();
    }

    pub fn readEvent(self: Self) !Event {
        var buffer: [3]u8 = undefined;
        while (true) {
            const n = try self.device.read(&buffer);
            std.debug.assert(n == 3);

            const data = midi.Message.parse(buffer[0..3]);
            switch (data) {
                .note_on => |value| {
                    if (self.noteToKey(value.note)) |key| {
                        return Event{ .pressed = key };
                    }
                },
                .note_off => |value| {
                    if (self.noteToKey(value.note)) |key| {
                        return Event{ .released = key };
                    }
                },
                else => {},
            }
        }
    }

    fn noteToKey(self: Self, note: u8) ?steno.Key {
        const isLeftHand = note < self.root;
        const relative = if (isLeftHand) self.root - note else note - self.root;
        if (isLeftHand) {
            return if (relative >= mapping_left.len) null else mapping_left[relative];
        } else {
            return if (relative >= mapping_right.len) null else mapping_right[relative];
        }
    }
};
