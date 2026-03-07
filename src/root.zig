//! By convention, root.zig is the root source file when making a library.

pub const MessageType = enum(u4) {
    note_off = 0x8,
    note_on = 0x9,
    poly_key_pressure = 0xa,
    control_change = 0xb,
    program_change = 0xc,
    channel_pressure = 0xd,
    pitch_bend = 0xe,
};

pub const Status = packed struct(u8) {
    data: u4,
    type: MessageType,
};
