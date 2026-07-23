const std = @import("std");
const sdl = @import("sdl3");

const screen_width = 500;
const screen_height = 500;
const map_width = 100;
const map_height = 100;

const window_name = "falling sand";
const max_fps = 60.0;

const Tile = enum { Empty, Stone, Sand, Water };
const all_tiles = [_]Tile{ .Empty, .Stone, .Sand, .Water };

const empty_color = [_]u8{ 0, 0, 0, 255 };
const stone_color = [_]u8{ 100, 100, 100, 255 };
const sand_color = [_]u8{ 0, 255, 255, 255 };
const water_color = [_]u8{ 255, 0, 0, 255 };

const App = struct {
    allocator: std.mem.Allocator,
    running: bool,
    flags: sdl.InitFlags,
    window: sdl.video.Window,
    fps_limit: sdl.extras.FramerateCapper(f32),
    dt: f32,
    map: []Tile,
    current_tile: usize,
    last_mouse_x: f32,
    last_mouse_y: f32,
    mouse_x: f32,
    mouse_y: f32,
    drawing: bool,
    std_init: std.process.Init,
    rand_impl: std.Random.IoSource,
    width_ratio: f32,
    height_ratio: f32,

    pub fn init(allocator: std.mem.Allocator, std_init: std.process.Init) !App {
        const flags = sdl.InitFlags{ .video = true };
        try sdl.init(flags);

        const window = try sdl.video.Window.init("falling sand", screen_width, screen_height, .{});
        const fps_limit = sdl.extras.FramerateCapper(f32){ .mode = .{ .limited = max_fps } };

        var map = try allocator.alloc(Tile, map_width * map_height);
        @memset(map[0..], Tile.Empty);

        const rand_impl = std.Random.IoSource{ .io = std_init.io };

        const width_ratio = @as(f32, @floatFromInt(screen_width)) / @as(f32, @floatFromInt(map_width));
        const height_ratio = @as(f32, @floatFromInt(screen_height)) / @as(f32, @floatFromInt(map_height));

        return .{ .allocator = allocator, .running = true, .flags = flags, .window = window, .fps_limit = fps_limit, .dt = 0.0, .map = map, .current_tile = 0, .last_mouse_x = 0.0, .last_mouse_y = 0.0, .mouse_x = 0.0, .mouse_y = 0.0, .drawing = false, .std_init = std_init, .rand_impl = rand_impl, .width_ratio = width_ratio, .height_ratio = height_ratio };
    }
    pub fn start(self: *App) !void {
        try self.gameLoop();
    }
    fn gameLoop(self: *App) !void {
        while (self.running) {
            self.dt = self.fps_limit.delay();

            self.handleEvents();
            self.simulate();
            self.draw();
            try self.render();
        }
    }
    fn handleEvents(self: *App) void {
        self.last_mouse_x = self.mouse_x;
        self.last_mouse_y = self.mouse_y;

        while (sdl.events.poll()) |event| {
            switch (event) {
                .terminating => self.running = false,
                .quit => self.running = false,
                .mouse_button_down => |button| switch (button.button) {
                    .left => self.drawing = true,
                    .right => self.cycleSelectedTile(),
                    else => {},
                },
                .mouse_button_up => |button| switch (button.button) {
                    .left => self.drawing = false,
                    else => {},
                },
                .mouse_motion => |motion| {
                    self.mouse_x = motion.x;
                    self.mouse_y = motion.y;
                },
                else => {},
            }
        }
    }
    fn draw(self: *App) void {
        if (!self.drawing) {
            return;
        }

        if (self.last_mouse_x < 0.0 or self.last_mouse_y < 0.0 or self.last_mouse_x >= screen_width or self.last_mouse_y >= screen_height) {
            return;
        }

        if (self.mouse_x < 0.0 or self.mouse_y < 0.0 or self.mouse_x >= screen_width or self.mouse_y >= screen_height) {
            return;
        }

        const tile = all_tiles[self.current_tile];

        const x0: i32 = @trunc(self.mouse_x / self.width_ratio);
        const y0: i32 = @trunc(self.mouse_y / self.height_ratio);
        const x1: i32 = @trunc(self.last_mouse_x / self.width_ratio);
        const y1: i32 = @trunc(self.last_mouse_y / self.height_ratio);

        if (@abs(x1 - x0) > @abs(y1 - y0)) {
            if (x1 > x0) {
                self.drawLineH(x0, y0, x1, y1, tile);
            } else {
                self.drawLineH(x1, y1, x0, y0, tile);
            }
        } else {
            if (y1 > y0) {
                self.drawLineV(x0, y0, x1, y1, tile);
            } else {
                self.drawLineV(x1, y1, x0, y0, tile);
            }
        }
    }
    fn drawLineH(self: *App, x0: i32, y0: i32, x1: i32, y1: i32, tile: Tile) void {
        const dx = x1 - x0;
        var dy = y1 - y0;

        var dir: i32 = 1;

        if (dy < 0) {
            dir = -1;
            dy = -dy;
        }

        var p = 2 * dy - dx;
        var y = y0;

        for (@intCast(x0)..@intCast(x1 + 1)) |x| {
            const index = idx(x, @intCast(y), map_width);
            self.map[index] = tile;

            if (p >= 0) {
                y += dir;
                p += 2 * (dy - dx);
            } else {
                p += 2 * dy;
            }
        }
    }

    fn drawLineV(self: *App, x0: i32, y0: i32, x1: i32, y1: i32, tile: Tile) void {
        var dx = x1 - x0;
        const dy = y1 - y0;

        var dir: i32 = 1;

        if (dx < 0) {
            dir = -1;
            dx = -dx;
        }

        var p = 2 * dx - dy;
        var x = x0;

        for (@intCast(y0)..@intCast(y1 + 1)) |y| {
            const index = idx(@intCast(x), y, map_width);
            self.map[index] = tile;

            if (p >= 0) {
                x += dir;
                p += 2 * (dx - dy);
            } else {
                p += 2 * dx;
            }
        }
    }
    fn cycleSelectedTile(self: *App) void {
        self.current_tile += 1;

        if (self.current_tile >= all_tiles.len) {
            self.current_tile = 0;
        }
    }
    fn render(self: *App) !void {
        const surface = try self.window.getSurface();
        const pixels = surface.getPixels().?;

        for (0..screen_height) |y| {
            for (0..screen_width) |x| {
                const map_x: usize = @trunc(@as(f32, @floatFromInt(x)) / self.width_ratio);
                const map_y: usize = @trunc(@as(f32, @floatFromInt(y)) / self.height_ratio);

                const screen_idx = idx(x, y, screen_width) * 4;
                const map_idx = idx(map_x, map_y, map_width);

                const color = switch (self.map[map_idx]) {
                    .Empty => empty_color,
                    .Stone => stone_color,
                    .Sand => sand_color,
                    .Water => water_color,
                };

                for (0..4) |i| {
                    pixels[screen_idx + i] = color[i];
                }
            }
        }

        try self.window.updateSurface();
    }
    fn simulate(self: *App) void {
        var y: usize = map_height - 1;

        while (y > 0) {
            y -= 1;

            for (0..map_width) |x| {
                const index = idx(x, y, map_height);

                switch (self.map[index]) {
                    .Sand => self.simulate_sand(x, y),
                    .Water => self.simulate_water(x, y),
                    else => {},
                }
            }
        }
    }
    fn simulate_sand(self: *App, x: usize, y: usize) void {
        const rand = self.rand_impl.interface();

        const index = idx(x, y, map_width);

        const below = blk: {
            const new_y = y + 1;

            if (new_y >= map_height) {
                break :blk null;
            }

            break :blk idx(x, new_y, map_width);
        };

        const left = blk: {
            if (x == 0) {
                break :blk null;
            }

            const new_x = x - 1;

            break :blk idx(new_x, y, map_width);
        };

        const left_corner = blk: {
            if (x == 0) {
                break :blk null;
            }

            const new_x = x - 1;
            const new_y = y + 1;

            if (new_y >= map_height) {
                break :blk null;
            }

            break :blk idx(new_x, new_y, map_width);
        };

        const right = blk: {
            const new_x = x + 1;

            if (new_x >= map_width) {
                break :blk null;
            }

            break :blk idx(new_x, y, map_width);
        };

        const right_corner = blk: {
            const new_x = x + 1;
            const new_y = y + 1;

            if (new_x >= map_width) {
                break :blk null;
            }

            if (new_y >= map_height) {
                break :blk null;
            }

            break :blk idx(new_x, new_y, map_width);
        };

        if (below != null) {
            if (self.map[below.?] == .Empty or self.map[below.?] == .Water) {
                const temp = self.map[below.?];
                self.map[below.?] = self.map[index];
                self.map[index] = temp;
                return;
            }
        }

        const rand_bool = rand.boolean();

        if (rand_bool) {
            if (left != null) {
                if (self.map[left.?] == .Empty or self.map[left.?] == .Water) {
                    if (left_corner != null) {
                        if (self.map[left_corner.?] == .Empty or self.map[left_corner.?] == .Water) {
                            const temp = self.map[left_corner.?];
                            self.map[left_corner.?] = self.map[index];
                            self.map[index] = temp;
                            return;
                        }
                    }
                }
            }
        } else {
            if (right != null) {
                if (self.map[right.?] == .Empty or self.map[right.?] == .Water) {
                    if (right_corner != null) {
                        if (self.map[right_corner.?] == .Empty or self.map[right_corner.?] == .Water) {
                            const temp = self.map[right_corner.?];
                            self.map[right_corner.?] = self.map[index];
                            self.map[index] = temp;
                            return;
                        }
                    }
                }
            }
        }
    }
    fn simulate_water(self: *App, x: usize, y: usize) void {
        const rand = self.rand_impl.interface();

        const index = idx(x, y, map_width);

        const below = blk: {
            const new_y = y + 1;

            if (new_y >= map_height) {
                break :blk null;
            }

            break :blk idx(x, new_y, map_width);
        };

        const left = blk: {
            if (x == 0) {
                break :blk null;
            }

            const new_x = x - 1;

            break :blk idx(new_x, y, map_width);
        };

        const right = blk: {
            const new_x = x + 1;

            if (new_x >= map_width) {
                break :blk null;
            }

            break :blk idx(new_x, y, map_width);
        };

        if (below != null) {
            if (self.map[below.?] == .Empty) {
                const temp = self.map[below.?];
                self.map[below.?] = self.map[index];
                self.map[index] = temp;
                return;
            }
        }

        const rand_bool = rand.boolean();

        if (rand_bool) {
            if (left != null) {
                if (self.map[left.?] == .Empty) {
                    const temp = self.map[left.?];
                    self.map[left.?] = self.map[index];
                    self.map[index] = temp;
                    return;
                }
            }
        } else {
            if (right != null) {
                if (self.map[right.?] == .Empty) {
                    const temp = self.map[right.?];
                    self.map[right.?] = self.map[index];
                    self.map[index] = temp;
                    return;
                }
            }
        }
    }
    pub fn deinit(self: *App) void {
        self.window.deinit();
        sdl.quit(self.flags);
        sdl.shutdown();

        self.allocator.free(self.map);
    }
};
pub fn main(init: std.process.Init) !void {
    var allocator = std.heap.DebugAllocator(.{}).init;
    const gpa = allocator.allocator();
    var app = try App.init(gpa, init);
    try app.start();

    defer {
        app.deinit();
        _ = allocator.deinit();
    }
}
fn idx(x: usize, y: usize, width: usize) usize {
    return y * width + x;
}
