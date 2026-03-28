const std = @import("std");
const steno = @import("steno");

const Map = std.AutoHashMapUnmanaged(steno.Stroke, []const u8);

pub const Dictionary = struct {
    allocator: std.mem.Allocator,
    map: Map,

    pub fn fromJson(path: []const u8, alloc: std.mem.Allocator) !Dictionary {
        const file = try std.fs.cwd().readFileAlloc(alloc, path, 1024 * 1024 * 10);
        defer alloc.free(file);

        const json = try std.json.parseFromSlice(std.json.Value, alloc, file, .{});
        defer json.deinit();

        const obj: std.json.ObjectMap = json.value.object;

        var mapping = Map.empty;

        for (obj.keys()) |key| {
            if (std.mem.indexOfScalar(u8, key, '/') != null) {
                continue;
            }

            const value = obj.get(key).?.string;
            if (std.mem.indexOfAny(u8, value, "^{}") != null) {
                continue;
            }

            const stroke = try steno.Stroke.parse(key);
            if (mapping.get(stroke)) |existing| {
                if (!std.mem.eql(u8, existing, value)) {
                    std.debug.print("CONFLICT for {f}: {s} vs. {s}\n", .{ stroke, existing, value });
                }
                continue;
            }

            const cloned = try alloc.alloc(u8, value.len);
            @memcpy(cloned, value);

            try mapping.put(alloc, stroke, cloned);
        }

        return Dictionary{ .allocator = alloc, .map = mapping };
    }

    pub fn deinit(self: *Dictionary) void {
        var it = self.map.valueIterator();
        while (it.next()) |next| {
            self.allocator.free(next.*);
        }
        self.map.deinit(self.allocator);
    }
};
