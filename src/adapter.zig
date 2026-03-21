const chord = @import("chords");

const Self = @This();
const mappingLeft = [_]chord.ChordKey{ .backspace, .num_mod, .o, .a, .h, .r_left, .p_left, .w, .t_left, .k, .s_left, .s_left };
const mappingRight = [_]chord.ChordKey{ .backspace, .num_mod, .e, .u, .f, .r_right, .p_right, .b, .l, .g, .s_right, .t_right, .z, .d };

root: u8,

pub fn init(root: u8) @This() {
    return .{ .root = root };
}

pub fn noteToKey(self: Self, note: u8) ?chord.ChordKey {
    const isLeftHand = note < self.root;
    const relative = if (isLeftHand) self.root - note else note - self.root;
    if (isLeftHand) {
        return if (relative >= mappingLeft.len) null else mappingLeft[relative];
    } else {
        return if (relative >= mappingRight.len) null else mappingRight[relative];
    }
}
