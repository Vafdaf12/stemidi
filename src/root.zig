//! By convention, root.zig is the root source file when making a library.

const std = @import("std");

/// A MIDI status byte contains one of the following messages
pub const MessageType = enum(u4) {
    note_off = 0x8,
    note_on = 0x9,
    control_change = 0xb,

    poly_key_pressure = 0xa,
    program_change = 0xc,
    channel_pressure = 0xd,
    pitch_bend = 0xe,
};

/// MIDI control changes have some pre-assigned numbers.
pub const ControlType = enum(u8) {
    bank_select = 0,
    modulation_wheel = 1,
    breath_controller = 2,
    foot_controller = 4,
    portamento_time = 5,
    data_entry_msb = 6,
    channel_volume = 7,
    balance = 8,
    pan = 10,
    expression_controller = 11,
    effect_control_1 = 12,
    effect_control_2 = 13,

    // Switches
    damper_pedal = 64,
    portamento_on_off = 65,
    sostenuto = 66,
    soft_pedal = 67,

    // Sound Controllers
    sound_variation = 70,
    timbre = 71,
    release_time = 72,
    attack_time = 73,
    brightness = 74,

    // Effects
    effects_1_depth = 91,
    effects_2_depth = 92,
    effects_3_depth = 93,

    // Parameter Numbers
    nrpn_lsb = 98,
    nrpn_msb = 99,
    rpn_lsb = 100,
    rpn_msb = 101,

    // Allow for undefined/custom values
    _,
};

const NoteData = packed struct(u16) { velocity: u8, note: u8 };
const ControlData = packed struct(u16) { value: u8, control: ControlType };
const PitchBendData = packed struct(u16) { amount: u8, other: u8 };

/// Each message in MIDI starts off with a status byte.
pub const Status = packed struct(u8) {
    data: u4,
    type: MessageType,
};

pub const Message = union(MessageType) {
    note_off: NoteData,
    note_on: NoteData,
    control_change: ControlData,

    poly_key_pressure: [2]u8,
    program_change: [2]u8,
    channel_pressure: [2]u8,
    pitch_bend: PitchBendData,

    pub fn parse(message: []u8) ?Message {
        const status: Status = @bitCast(message[0]);
        const data = std.mem.readInt(u16, message[1..3], .big);

        return switch (status.type) {
            .note_off => Message{ .note_off = @bitCast(data) },
            .note_on => Message{ .note_on = @bitCast(data) },
            .control_change => Message{ .control_change = @bitCast(data) },
            .poly_key_pressure => Message{ .poly_key_pressure = @bitCast(data) },
            .program_change => Message{ .program_change = @bitCast(data) },
            .channel_pressure => Message{ .channel_pressure = @bitCast(data) },
            .pitch_bend => Message{ .pitch_bend = @bitCast(data) },
        };
    }
};
