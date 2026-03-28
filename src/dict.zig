const std = @import("std");
const steno = @import("steno");

const PrefixNode = struct {
    const Self = @This();

    value: ?[]const u8 = null,
    children: std.AutoHashMapUnmanaged(steno.Stroke, usize) = .empty,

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

    pub fn readStroke(self: Self, stroke: steno.Stroke, state: usize) ?usize {
        if (state >= self.nodes.items.len) {
            return null;
        }
        return self.nodes.items[state].children.get(stroke);
    }

    pub fn expandState(self: Self, state: usize) ?[]const u8 {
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

        const root: *PrefixNode = &nodes.items[0];
        for (obj.keys()) |key| {
            if (std.mem.indexOfScalar(u8, key, '/') != null) {
                continue;
            }

            const value = obj.get(key).?.string;
            if (std.mem.indexOfAny(u8, value, "^{}") != null) {
                continue;
            }

            const stroke = try steno.Stroke.parse(key);

            if (root.children.get(stroke)) |i| {
                if (nodes.items[i].value) |existing| {
                    if (!std.mem.eql(u8, existing, value)) {
                        std.debug.print("CONFLICT for {f}: {s} vs. {s}\n", .{ stroke, existing, value });
                    }
                }
                continue;
            }

            const cloned = try alloc.alloc(u8, value.len);
            @memcpy(cloned, value);
            const id = nodes.items.len;
            try nodes.append(alloc, .{ .value = cloned });

            try root.children.put(alloc, stroke, id);
        }

        return Dictionary{ .allocator = alloc, .nodes = nodes };
    }

    pub fn deinit(self: *Dictionary) void {
        for (self.nodes.items) |*node| {
            node.deinit(self.allocator);
        }

        self.nodes.deinit(self.allocator);
    }
};
