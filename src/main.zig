const std = @import("std");
const rl = @import("rl");
const c = @cImport({
    @cInclude("X11/Xlib.h");
    @cInclude("X11/Xatom.h");
    @cInclude("X11/Xutil.h");
    @cInclude("external/glfw/include/GLFW/glfw3.h");
    @cDefine("GLFW_EXPOSE_NATIVE_X11", "");
    @cInclude("external/glfw/include/GLFW/glfw3native.h");
});

const screen_width = 500;
const screen_height = 50;

const sec_per_min = 60;
const min_per_hour = 60;

pub fn main() !void {
    rl.SetTraceLogLevel(.@"error");

    rl.InitWindow(screen_width, screen_height, "study???");
    defer rl.CloseWindow();

    rl.SetExitKey(.null);

    rl.SetTargetFPS(300);

    rl.InitAudioDevice();
    defer rl.CloseAudioDevice();

    const switch_sfx = rl.LoadSound("study_timer_assets/switch.mp3");
    defer rl.UnloadSound(switch_sfx);

    const done_sfx = rl.LoadSound("study_timer_assets/done.mp3");
    defer rl.UnloadSound(done_sfx);

    var state: enum {
        ask_start_interval,
        ask_total_time,
        running,
        taking_break,
        requesting_switch,
        requesting_skip,
        @"yipeee!!! :D",
    } = .ask_start_interval;
    var task: enum { work, fun } = .work;

    var text_buf: [16]u8 = undefined;
    var text: std.ArrayList(u8) = .initBuffer(&text_buf);

    var interval_sec: f32 = 0;
    var total_time_sec: f32 = 0;

    var total_sec: f32 = 0;
    var remaining_sec: f32 = 0;
    var break_sec: f32 = 0;

    var paused: bool = false;
    var show_help: bool = false;

    while (!rl.WindowShouldClose()) {
        const dt = rl.GetFrameTime();

        if (rl.IsKeyReleased(.h)) {
            show_help = !show_help;
            if (show_help) {
                rl.SetWindowSize(screen_width, 300);
            } else {
                rl.SetWindowSize(screen_width, screen_height);
            }
        }

        if (show_help) {
            rl.BeginDrawing();
            defer rl.EndDrawing();

            rl.ClearBackground(.black);

            drawText(
                \\erm... hi :3c
                \\soooo...
                \\
                \\ H -> help/unhelp
                \\ P -> pause/unpause
                \\ B -> take a break!
                \\ S -> skip current task
                \\ ENTER -> swap on swap screen
            , 5, 5, 30, .white);

            continue;
        }

        if (rl.IsKeyPressed(.p)) paused = !paused;

        switch (state) {
            .ask_start_interval => {
                inputFloat(&text);
                if (checkForSubmit(text)) |num| {
                    interval_sec = num * sec_per_min;
                    text.clearRetainingCapacity();
                    state = .ask_total_time;
                }

                rl.BeginDrawing();
                defer rl.EndDrawing();

                rl.ClearBackground(.black);

                drawText("Start Interval (Mins): ", 5, 5, 30, .white);
                drawTextBuf(text, 5 + rl.MeasureText("Start Interval (Mins): ", 30));
            },
            .ask_total_time => {
                inputFloat(&text);
                if (checkForSubmit(text)) |num| {
                    total_time_sec = num * sec_per_min * min_per_hour;
                    text.clearRetainingCapacity();
                    state = .running;

                    remaining_sec = interval_sec;
                }

                rl.BeginDrawing();
                defer rl.EndDrawing();

                rl.ClearBackground(.black);

                drawText("Total Study Time (Hours): ", 5, 5, 30, .white);
                drawTextBuf(text, 5 + rl.MeasureText("Total Study Time (Hours): ", 30));
            },
            .running => {
                if (!paused) {
                    remaining_sec -= dt;
                    total_sec += dt;
                }

                if (rl.IsKeyPressed(.s)) {
                    state = .requesting_skip;
                    continue;
                } else if (total_sec >= total_time_sec) {
                    state = .@"yipeee!!! :D";
                    remaining_sec = 0;
                    rl.PlaySound(done_sfx);
                    continue;
                } else if (remaining_sec <= 0) {
                    startSwap(&state, &task, &remaining_sec, &interval_sec, switch_sfx);
                } else if (task == .work and rl.IsKeyPressed(.b)) {
                    state = .taking_break;
                    break_sec = 5 * sec_per_min;
                    rl.SetWindowTitle("take a break!!!");
                }

                var buf: [16]u8 = undefined;
                const str = std.fmt.bufPrint(&buf, "{d:0>2}:{d:0>2}:{d:0>2.0}", .{
                    @floor(remaining_sec / 60),
                    @floor(@mod(remaining_sec, 60)),
                    @mod(remaining_sec, 1) * 100,
                }) catch "???";

                rl.BeginDrawing();
                defer rl.EndDrawing();

                rl.ClearBackground(.black);

                drawText(str, 5, 5, 30, rl.ColorAlpha(.white, if (paused) 0.3 else 1));

                rl.DrawRectangle(0, 35, @intFromFloat((remaining_sec / interval_sec) * screen_width), 5, .white);
                rl.DrawRectangle(0, 40, @intFromFloat((total_sec / total_time_sec) * screen_width), 5, .green);
            },
            .requesting_skip => {
                if (rl.IsKeyPressed(.y)) {
                    startSwap(&state, &task, &remaining_sec, &interval_sec, switch_sfx);
                } else if (rl.IsKeyPressed(.n)) {
                    state = .running;
                }

                rl.BeginDrawing();
                defer rl.EndDrawing();

                rl.ClearBackground(.black);
                rl.DrawText("r u sure u wanna skip? (y/n)", 5, 5, 30, .white);
            },
            .taking_break => {
                break_sec -= dt;

                if (break_sec <= 0) {
                    state = .requesting_switch;
                    rl.PlaySound(switch_sfx);
                }

                var buf: [32]u8 = undefined;
                const str = std.fmt.bufPrint(&buf, "relax :) {d:0>2}:{d:0>2}:{d:0>2.0}", .{
                    @floor(break_sec / 60),
                    @floor(@mod(break_sec, 60)),
                    @mod(break_sec, 1) * 100,
                }) catch "???";

                rl.BeginDrawing();
                defer rl.EndDrawing();

                rl.ClearBackground(.black);

                drawText(str, 5, 5, 30, .white);

                rl.DrawRectangle(0, 35, @intFromFloat((break_sec / (5 * sec_per_min)) * screen_width), 5, .white);
            },
            .requesting_switch => {
                var buf: [32]u8 = undefined;

                if (rl.IsKeyPressed(.enter)) {
                    state = .running;
                    rl.StopSound(switch_sfx);

                    const str = std.fmt.bufPrintZ(&buf, "{s}???", .{@tagName(task)}) catch "???";
                    rl.SetWindowTitle(str);
                }

                const str = std.fmt.bufPrint(&buf, "SWITCH TO {s}!!!", .{@tagName(task)}) catch "???";

                rl.BeginDrawing();
                defer rl.EndDrawing();

                rl.ClearBackground(.black);

                if (@mod(@floor(rl.GetTime()), 2) == 0) {
                    rl.DrawRectangleLinesEx(.init(0, 0, rl.GetScreenWidthF(), rl.GetScreenHeightF()), 5, .red);
                }

                drawText(str, 5, 5, 30, .white);
            },
            .@"yipeee!!! :D" => {
                remaining_sec += dt;
                if (!rl.IsSoundPlaying(done_sfx)) {
                    return;
                }

                rl.BeginDrawing();
                defer rl.EndDrawing();

                rl.ClearBackground(.black);

                drawText("YIPEEE :D!!!", 5, 5, 30, .white);
            },
        }
    }
}

fn demandAttention(handle: *anyopaque) void {
    const display = c.glfwGetX11Display() orelse {
        std.log.warn("TODO: Can't set attention, only works on X11. sorry :P", .{});
        return;
    };
    const window = c.glfwGetX11Window(@ptrCast(handle));

    const wmHints = c.XAllocWMHints();
    wmHints.*.flags = c.XUrgencyHint;
    _ = c.XSetWMHints(display, window, wmHints);
    _ = c.XFree(wmHints);
    _ = c.XFlush(display);
}

fn startSwap(state_ptr: anytype, task_ptr: anytype, remaining_sec_ptr: anytype, interval_sec_ptr: anytype, switch_sfx: anytype) void {
    task_ptr.* = switch (task_ptr.*) {
        .work => .fun,
        .fun => .work,
    };
    state_ptr.* = .requesting_switch;
    interval_sec_ptr.* = newInterval(task_ptr.*, interval_sec_ptr.*);
    remaining_sec_ptr.* = interval_sec_ptr.*;
    rl.PlaySound(switch_sfx);
    demandAttention(rl.GetWindowHandle().?);
}

fn newInterval(task: anytype, interval_sec: anytype) f32 {
    // work needs to be 30 min intervals and 20 min fun intervals,
    // both need to increase independently to their own times,
    // but were not doing that... its really scuffed rn lol
    return switch (task) {
        .work => if (interval_sec == 20 * sec_per_min) 30 * sec_per_min else @min(interval_sec + sec_per_min * 5, 30 * sec_per_min),
        .fun => @min(interval_sec + sec_per_min * 5, 20 * sec_per_min),
    };
}

fn inputFloat(text_buf: *std.ArrayList(u8)) void {
    const char = rl.GetCharPressed();
    switch (char) {
        '.', '0'...'9' => text_buf.appendBounded(@intCast(char)) catch {},
        else => {},
    }
    if (rl.IsKeyPressed(.backspace)) {
        _ = text_buf.pop();
    }
}

fn checkForSubmit(text_buf: std.ArrayList(u8)) ?f32 {
    if (rl.IsKeyPressed(.enter)) {
        return std.fmt.parseFloat(f32, std.mem.trim(u8, text_buf.items, " \t")) catch {
            return null;
        };
    }
    return null;
}

fn drawTextBuf(text_buf: std.ArrayList(u8), x: c_int) void {
    drawText(text_buf.items, x, 5, 30, .white);
}

pub fn drawText(text: []const u8, posX: c_int, posY: c_int, font_size: c_int, color: rl.Color) void {
    drawTextV(text, .{ .x = @floatFromInt(posX), .y = @floatFromInt(posY) }, font_size, color);
}

pub fn drawTextV(text: []const u8, pos: rl.Vector2, font_size: c_int, color: rl.Color) void {
    var font_size_ = font_size;

    if (rl.GetFontDefault().texture.id != 0) {
        const default_font_size = 10; // Default Font chars height in pixel
        if (font_size_ < default_font_size) font_size_ = default_font_size;
        const spacing = @divFloor(font_size_, default_font_size);

        drawTextEx(rl.GetFontDefault(), text, pos, font_size_, @floatFromInt(spacing), color);
    }
}

/// Draw text using Font
/// NOTE: chars spacing is NOT proportional to fontSize
pub fn drawTextEx(_font: rl.Font, text: []const u8, position: rl.Vector2, _fontSize: c_int, spacing: f32, tint: rl.Color) void {
    var font = _font;
    const fontSize: f32 = @floatFromInt(_fontSize);

    if (font.texture.id == 0) font = rl.GetFontDefault(); // Security check in case of not valid font

    var textOffsetY: f32 = 0; // Offset between lines (on linebreak '\n')
    var textOffsetX: f32 = 0; // Offset X to next character to draw

    const scaleFactor: f32 = fontSize / @as(f32, @floatFromInt(font.baseSize)); // Character quad scaling factor

    var i: usize = 0;
    while (i < text.len) {
        // Get next codepoint from byte string and glyph index in font
        var codepointByteCount: c_int = 0;
        const codepoint = rl.GetCodepointNext(text[i..].ptr, &codepointByteCount);
        const index: usize = @intCast(rl.GetGlyphIndex(font, codepoint));

        if (codepoint == '\n') {
            // NOTE: Line spacing is a global variable, use SetTextLineSpacing() to setup
            textOffsetY += fontSize;
            textOffsetX = 0.0;
        } else {
            if ((codepoint != ' ') and (codepoint != '\t')) {
                rl.DrawTextCodepoint(font, codepoint, .{ .x = position.x + textOffsetX, .y = position.y + textOffsetY }, fontSize, tint);
            }

            if (font.glyphs[index].advanceX == 0) {
                textOffsetX += (font.recs[index].width * scaleFactor + spacing);
            } else {
                const advance_x: f32 = @floatFromInt(font.glyphs[index].advanceX);
                textOffsetX += (advance_x * scaleFactor + spacing);
            }
        }

        i += @intCast(codepointByteCount); // Move text bytes counter to next codepoint
    }
}
