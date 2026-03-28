const std = @import("std");
const steno = @import("steno");
const midi = @import("midi");

const config = @import("config");

pub const Event = union(enum) {
    pressed: steno.Key,
    released: steno.Key,
};

const c = @cImport({
    @cInclude("linux/input.h");
    @cInclude("fcntl.h");
    @cInclude("unistd.h");
    @cInclude("termios.h");
});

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

    pub fn deinit(self: Self) void {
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

pub const KeyboardAdapter = if (!config.debug)
    @compileError("Keyboard adapter is only supported in debug builds")
else
    struct {
        const Self = @This();

        device: std.fs.File,
        termios_state: c.struct_termios,

        /// Requires root access to open the event device in `/dev/input/eventX`.
        /// Use `evtest` to figure out the right device.
        pub fn init(device_path: []const u8) !Self {
            const file = try std.fs.openFileAbsolute(device_path, .{ .mode = .read_only });
            const state = try Self.disableEcho();
            return .{ .device = file, .termios_state = state };
        }

        pub fn deinit(self: Self) void {
            Self.restoreEcho(self.termios_state);
            self.device.close();
        }

        pub fn readEvent(self: Self) !Event {
            var ev: c.struct_input_event = undefined;
            const size = @sizeOf(c.struct_input_event);

            while (true) {
                const bytes_read = try self.device.read(std.mem.asBytes(&ev));
                if (bytes_read < size) continue;

                // EV_KEY is the type for keyboard buttons
                if (ev.type == c.EV_KEY) {
                    if (self.codeToKey(ev.code)) |key| {
                        return switch (ev.value) {
                            1 => Event{ .pressed = key }, // Key Down
                            0 => Event{ .released = key }, // Key Up
                            else => continue, // Ignore repeat (value: 2)
                        };
                    }
                }
            }
        }

        fn codeToKey(self: Self, code: u16) ?steno.Key {
            _ = self;
            return switch (code) {
                // Linux Keycodes (from <linux/input-event-codes.h>)
                c.KEY_1...c.KEY_0 => .num_mod,
                c.KEY_Q => .s_left,
                c.KEY_W => .t_left,
                c.KEY_E => .p_left,
                c.KEY_R => .h,
                c.KEY_A => .s_left,
                c.KEY_S => .k,
                c.KEY_D => .w,
                c.KEY_F => .r_left,
                c.KEY_T, c.KEY_G => .backspace,
                c.KEY_C => .a,
                c.KEY_V => .o,
                c.KEY_B => .e,
                c.KEY_N => .u,
                c.KEY_Y => .f,
                c.KEY_U => .p_right,
                c.KEY_I => .l,
                c.KEY_O => .t_right,
                c.KEY_P => .d,
                c.KEY_H => .r_right,
                c.KEY_J => .b,
                c.KEY_K => .g,
                c.KEY_L => .s_right,
                c.KEY_SEMICOLON => .z,
                else => null,
            };
        }
        fn disableEcho() !c.struct_termios {
            const fd = std.fs.File.stdin().handle;
            var term: c.struct_termios = undefined;

            if (c.tcgetattr(fd, &term) != 0) return error.GetTermAttrFailed;

            const original = term;

            // ~ECHO disables printing of keys
            // ~ICANON disables line buffering (process keys immediately)
            term.c_lflag &= ~(@as(c_uint, c.ECHO) | c.ICANON);

            if (c.tcsetattr(fd, c.TCSANOW, &term) != 0) return error.SetTermAttrFailed;

            return original;
        }

        fn restoreEcho(original: c.struct_termios) void {
            const fd = std.fs.File.stdin().handle;
            _ = c.tcsetattr(fd, c.TCSANOW, &original);
        }
    };
