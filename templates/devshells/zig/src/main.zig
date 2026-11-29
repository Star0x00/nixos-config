const std = @import("std");
const Io = std.Io;

pub fn main(init: std.process.Init) !void {
    var buf: [1024]u8 = undefined;
    var out: Io.File.Writer = .init(.stdout(), init.io, &buf);
    try out.interface.print("hello from zig\n", .{});
    try out.interface.flush();
}

test "add" {
    try std.testing.expectEqual(@as(u8, 3), 1 + 2);
}
