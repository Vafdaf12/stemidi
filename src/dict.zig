const std = @import("std");
const steno = @import("steno");

pub const StateId = usize;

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
    const NodeList = std.ArrayListUnmanaged(PrefixNode);

    allocator: std.mem.Allocator,
    nodes: NodeList,

    pub fn readStroke(self: Self, stroke: steno.Stroke, state: StateId) ?StateId {
        if (state >= self.nodes.items.len) {
            return null;
        }
        return self.nodes.items[state].children.get(stroke);
    }

    pub fn expandState(self: Self, state: StateId) ?[]const u8 {
        if (state >= self.nodes.items.len) {
            return null;
        }
        return self.nodes.items[state].value;
    }

    pub fn fromJson(path: []const u8, alloc: std.mem.Allocator) !Dictionary {
        const file = try std.fs.cwd().readFileAlloc(alloc, path, 1024 * 1024 * 10);
        defer alloc.free(file);

        const json = try std.json.parseFromSlice(std.json.Value, alloc, file, .{});
        defer json.deinit();

        const obj: std.json.ObjectMap = json.value.object;

        var nodes = try NodeList.initCapacity(alloc, obj.count());
        try nodes.append(alloc, .{});

        for (obj.keys()) |key| {
            const value = obj.get(key).?.string;
            if (std.mem.indexOfAny(u8, value, "^{}") != null) {
                // TODO: Implement control sequences
                continue;
            }

            var cur: *PrefixNode = &nodes.items[0];
            var it = std.mem.splitScalar(u8, key, '/');
            while (it.next()) |part| {
                const stroke = try steno.Stroke.parse(part);
                if (cur.children.get(stroke)) |next| {
                    cur = &nodes.items[next];
                } else {
                    try cur.children.put(alloc, stroke, @intCast(nodes.items.len));
                    try nodes.append(alloc, .{});
                    cur = &nodes.items[nodes.items.len - 1];
                }
            }

            if (cur.value) |existing| {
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
            cur.value = cloned;
        }

        return Dictionary{ .allocator = alloc, .nodes = nodes };
    }

    pub fn deinit(self: *Dictionary) void {
        for (self.nodes.items) |*node| {
            node.deinit(self.allocator);
        }

        self.nodes.deinit(self.allocator);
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
