const std = @import("std");

pub const Stroke = struct {
    state: KeySet,

    pub fn isPressed(self: Stroke, key: Key) bool {
        return self.state.contains(key);
    }
    pub fn pressedCount(self: Stroke) usize {
        return self.state.count();
    }

    pub fn format(self: Stroke, writer: *std.io.Writer) !void {
        const stenoOrder = "#STKPWHRAO*EUFRPBLGTSDZ";
        for (stenoOrder, 0..) |c, i| {
            const value: Key = @enumFromInt(i);
            if (self.state.contains(value)) {
                _ = try writer.write("\x1B[42;30m");
            } else {
                _ = try writer.write("\x1B[49;90m");
            }
            try writer.writeByte(c);
        }
        _ = try writer.write("\x1B[49;39m");
    }
};

pub const Key = enum(u8) {
    num_mod = 0,
    s_left = 1,
    t_left = 2,
    k = 3,
    p_left = 4,
    w = 5,
    h = 6,
    r_left = 7,
    a = 8,
    o = 9,
    backspace = 10,
    e = 11,
    u = 12,
    f = 13,
    r_right = 14,
    p_right = 15,
    b = 16,
    l = 17,
    g = 18,
    t_right = 19,
    s_right = 20,
    d = 21,
    z = 22,
};
const KeySet = std.enums.EnumSet(Key);

pub const ChordEngine = struct {
    accumulator: KeySet,
    current_state: KeySet,

    pub fn init() @This() {
        return .{
            .accumulator = KeySet.initEmpty(),
            .current_state = KeySet.initEmpty(),
        };
    }

    pub fn format(self: ChordEngine, writer: *std.io.Writer) !void {
        const acc = Stroke{ .state = self.accumulator };
        const cur = Stroke{ .state = self.current_state };

        _ = try writer.write("Accumulator: ");
        try acc.format(writer);
        _ = try writer.write("\nCurrent:     ");
        try cur.format(writer);
    }

    pub fn onPress(self: *ChordEngine, key: Key) void {
        self.accumulator.insert(key);
        self.current_state.insert(key);
    }
    pub fn onRelease(self: *ChordEngine, key: Key) ?Stroke {
        self.current_state.remove(key);
        if (self.current_state.count() == 0) {
            const state = self.accumulator;
            self.accumulator = KeySet.initEmpty();
            return .{ .state = state };
        }
        return null;
    }
};

test "ChordEngine emits a chord with a single key" {
    var engine = ChordEngine.init();
    engine.onPress(.a);

    const chord = engine.onRelease(.a).?;
    try std.testing.expect(chord.isPressed(.a));
    try std.testing.expect(chord.pressedCount() == 1);
}

test "ChordEngine does not emit a chord if a key is still down" {
    var engine = ChordEngine.init();
    engine.onPress(.a);
    engine.onPress(.b);

    const chord = engine.onRelease(.a);
    try std.testing.expect(chord == null);
}

test "ChordEngine emits a chord with multiple keys" {
    var engine = ChordEngine.init();
    engine.onPress(.a);
    engine.onPress(.b);
    _ = engine.onRelease(.b);

    const chord = engine.onRelease(.a).?;
    try std.testing.expect(chord.pressedCount() == 2);
    try std.testing.expect(chord.isPressed(.a));
    try std.testing.expect(chord.isPressed(.b));
}
