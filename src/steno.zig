const std = @import("std");

const stenoOrder = "#STKPWHRAO*EUFRPBLGTSDZ";

/// Maps a digit to its stenotype key
const numberToSteno = [10]usize{ 8, 0, 1, 3, 5, 7, 13, 15, 17, 19 };

pub const Stroke = struct {
    state: KeySet,

    pub const Error = error{ InvalidCharacter, InvalidOrdering };

    pub fn parse(arr: []const u8) Error!Stroke {
        var state = KeySet.initEmpty();
        var isRight = false;
        var lastIndex: ?usize = null;
        for (arr) |char| {
            if (char == '-') {
                isRight = true;
                continue;
            }

            const startIndex = if (lastIndex) |v| v + 1 else 0;

            var charIndex: usize = undefined;
            if (std.ascii.isDigit(char)) {
                state.insert(Key.num_mod);
                charIndex = numberToSteno[char - '0'];
            } else if (std.mem.indexOfScalarPos(u8, stenoOrder, startIndex, char)) |value| {
                charIndex = value;
            } else {
                if (std.mem.indexOfScalar(u8, stenoOrder, char) != null) {
                    return Error.InvalidOrdering;
                }
                return Error.InvalidCharacter;
            }

            var key = std.enums.fromInt(Key, charIndex) orelse unreachable;

            if (std.mem.indexOfScalar(u8, "AO*EU", char) != null) {
                isRight = true;
            }
            if (isRight) {
                key = switch (key) {
                    Key.s_left => Key.s_right,
                    Key.r_left => Key.r_right,
                    Key.t_left => Key.t_right,
                    Key.p_left => Key.p_right,
                    else => key,
                };
            }

            state.insert(key);
            lastIndex = charIndex;
        }

        return Stroke{ .state = state };
    }

    pub fn isPressed(self: Stroke, key: Key) bool {
        return self.state.contains(key);
    }
    pub fn pressedCount(self: Stroke) usize {
        return self.state.count();
    }

    pub fn format(self: Stroke, writer: *std.io.Writer) !void {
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
    pub fn onRelease(self: *ChordEngine, key: Key) void {
        self.current_state.remove(key);
    }

    pub fn takeChord(self: *ChordEngine) ?Stroke {
        if (self.current_state.count() != 0) {
            return null;
        }
        const state = self.accumulator;
        self.accumulator = KeySet.initEmpty();
        return Stroke{ .state = state };
    }
};

test "Stroke.parse handles basic single keys" {
    const Case = struct { input: []const u8, key: Key };

    const cases = [_]Case{
        // Left-hand side
        .{ .input = "S-", .key = Key.s_left },
        .{ .input = "P-", .key = Key.p_left },
        .{ .input = "R-", .key = Key.r_left },
        .{ .input = "T-", .key = Key.t_left },

        // Right-hand side
        .{ .input = "-S", .key = Key.s_right },
        .{ .input = "-P", .key = Key.p_right },
        .{ .input = "-R", .key = Key.r_right },
        .{ .input = "-T", .key = Key.t_right },

        // Vowels
        .{ .input = "A", .key = Key.a },
        .{ .input = "O", .key = Key.o },
        .{ .input = "E", .key = Key.e },
        .{ .input = "U", .key = Key.u },

        // Normal letters
        .{ .input = "K", .key = Key.k },
        .{ .input = "W", .key = Key.w },
        .{ .input = "H", .key = Key.h },
        .{ .input = "F", .key = Key.f },
        .{ .input = "B", .key = Key.b },
        .{ .input = "L", .key = Key.l },
        .{ .input = "G", .key = Key.g },
        .{ .input = "D", .key = Key.d },
        .{ .input = "Z", .key = Key.z },
    };

    for (cases) |case| {
        const stroke: ?Stroke = Stroke.parse(case.input) catch null;
        try std.testing.expect(stroke != null);
        try std.testing.expectEqual(stroke.?.pressedCount(), 1);
        try std.testing.expect(stroke.?.isPressed(case.key));
    }
}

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
