const std = @import("std");
const steno = @import("steno");

pub const StateId = usize;

const PrefixKey = struct { state: StateId, stroke: steno.Stroke };

const PrefixNode = struct {
    const Self = @This();

    value: ?[]const u8 = null,
    children: std.AutoHashMapUnmanaged(steno.Stroke, StateId) = .empty,

    fn deinit(self: *Self, allocator: std.mem.Allocator) void {
        if (self.value) |v| {
            allocator.free(v);
        }
        self.children.deinit(allocator);
    }
};

pub const Dictionary = struct {
    const Self = @This();
    const StateMap = std.AutoHashMapUnmanaged(PrefixKey, StateId);
    const StateValues = std.AutoHashMapUnmanaged(StateId, []const u8);

    allocator: std.mem.Allocator,
    map: StateMap,
    values: StateValues,

    pub fn readStroke(self: Self, stroke: steno.Stroke, state: StateId) ?StateId {
        return self.map.get(.{ .stroke = stroke, .state = state });
    }

    pub fn expandState(self: Self, state: StateId) ?[]const u8 {
        return self.values.get(state);
    }

    pub fn fromJson(path: []const u8, alloc: std.mem.Allocator) !Dictionary {
        const file = try std.fs.cwd().readFileAlloc(alloc, path, 1024 * 1024 * 10);
        defer alloc.free(file);

        const json = try std.json.parseFromSlice(std.json.Value, alloc, file, .{});
        defer json.deinit();

        const obj: std.json.ObjectMap = json.value.object;

        var map = StateMap.empty;
        var values = StateValues.empty;
        var state_count: StateId = 1;

        for (obj.keys()) |key| {
            const value = obj.get(key).?.string;
            if (std.mem.indexOfAny(u8, value, "^{}") != null) {
                // TODO: Implement control sequences
                continue;
            }

            var cur: StateId = 0;
            var it = std.mem.splitScalar(u8, key, '/');
            while (it.next()) |part| {
                const stroke = try steno.Stroke.parse(part);

                if (map.get(.{ .stroke = stroke, .state = cur })) |next| {
                    cur = next;
                } else {
                    try map.put(alloc, .{ .state = cur, .stroke = stroke }, state_count);
                    cur = state_count;
                    state_count += 1;
                }
            }

            if (values.get(cur)) |existing| {
                if (!std.mem.eql(u8, existing, value)) {
                    std.debug.print("CONFLICT on {s}: {s}. Skipped.\n", .{
                        key,
                        value,
                    });
                }
                continue;
            }

            const cloned = try alloc.alloc(u8, value.len);
            @memcpy(cloned, value);
            try values.put(alloc, cur, cloned);
        }

        return Dictionary{ .allocator = alloc, .map = map, .values = values };
    }

    pub fn deinit(self: *Dictionary) void {
        self.map.deinit(self.allocator);
        var it = self.values.valueIterator();
        while (it.next()) |val| {
            self.allocator.free(val.*);
        }
        self.values.deinit(self.allocator);
    }

    pub fn format(self: Self, writer: *std.io.Writer) !void {
        try self.formatNode(writer, 0, 0);
    }

    fn formatNode(self: Self, writer: *std.io.Writer, index: usize, depth: usize) !void {
        const node = self.nodes.items[index];
        var it = node.children.iterator();

        if (node.value) |expansion| {
            try writer.print("\"{s}\"\n", .{expansion});
        } else {
            try writer.print("Node {d}\n", .{index});
        }

        while (it.next()) |entry| {
            for (0..depth) |_| {
                _ = try writer.write("  ");
            }
            _ = try writer.write("| ");
            try writer.print("{f} -> ", .{entry.key_ptr.*});
            try self.formatNode(writer, entry.value_ptr.*, depth + 1);
        }
    }
};
