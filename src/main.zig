//! A starter Xila application: a window, a label and a button.
const std = @import("std");
/// `xila/graphics.h`, converted by `zig translate-c`. CMakeLists.txt makes this module.
const xila = @import("xila");

fn check(status: i32) !void {
    if (status != 0) return error.GraphicsCallFailed;
}

fn show(label: xila.XilaGraphicsObjectHandle, presses: u32) !void {
    var text: [32]u8 = undefined;
    try check(xila.xila_graphics_label_set_text(label, try std.fmt.bufPrintSentinel(&text, "Button presses: {d}", .{presses}, 0)));
}

fn run() !void {
    var window: xila.XilaGraphicsObjectHandle = undefined;
    var label: xila.XilaGraphicsObjectHandle = undefined;
    var button: xila.XilaGraphicsObjectHandle = undefined;
    var caption: xila.XilaGraphicsObjectHandle = undefined;
    try check(xila.xila_graphics_window_create(&window));
    // The name and the icon of the running application. shortcuts/main.json holds
    // the same values for the launcher.
    try check(xila.xila_graphics_window_set_icon(window, "Z", .{ .red = 53, .green = 107, .blue = 88 }));
    try check(xila.xila_graphics_window_set_caption(window, "Xila Zig App", 0));
    try check(xila.xila_graphics_object_set_flex_flow(window, xila.XILA_GRAPHICS_FLEX_FLOW_COLUMN));
    try check(xila.xila_graphics_label_create(window, &label));
    try show(label, 0);
    try check(xila.xila_graphics_button_create(window, &button));
    try check(xila.xila_graphics_label_create(button, &caption));
    try check(xila.xila_graphics_label_set_text(caption, "Press me"));

    var presses: u32 = 0;
    while (true) {
        var event: xila.XilaGraphicsEventRecord = undefined;
        var size: u32 = undefined;
        // The application sleeps here until the window has an event.
        try check(xila.xila_graphics_window_wait_event(window, std.math.maxInt(u32)));
        try check(xila.xila_graphics_window_pop_event(window, xila.XILA_GRAPHICS_EVENT_RECORD_VERSION, @ptrCast(&event), @sizeOf(@TypeOf(event)), &size));
        if (event.kind == xila.XILA_GRAPHICS_EVENT_CLOSE_REQUESTED) return;
        if (event.kind == xila.XILA_GRAPHICS_EVENT_CODE_CLICKED and event.target == button) {
            presses += 1;
            try show(label, presses);
        }
    }
}

/// The startup code of the SDK calls the C `main`.
export fn main() c_int {
    run() catch return 1;
    return 0;
}
