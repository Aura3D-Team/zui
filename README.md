# zui

An optional, retained UI toolkit: you build a widget tree once and change it through properties and signals. It depends on no window library and no GPU API. Events come in as plain values, and what to draw goes out as an array of rectangles, so it works with SDL, GLFW or any other window library, and can be tested without one.

```zig
var ui: zui.Ui = .init(allocator, .{});
defer ui.deinit();
const column = try ui.setContent(zui.widgets.Box, .{ .gap = 4 });
const button = try column.widget.add(zui.widgets.Button, .{ .name = "Launch" });
_ = try button.clicked.connect(&app, App.launch);

// Each frame. `toZui` is yours: one event of the window library in, one `zui.Event` out.
ui.resize(width, height, scale);
while (window.poll()) |event| {
    const is_used = if (toZui(event)) |input| try ui.handle(input) else false;
    if (!is_used) app.handle(event);
}
try ui.update(delta_seconds);
window.setCursor(ui.output().cursor);
if (ui.needsDraw()) renderer.draw(try ui.paint());
```

> Status: events, layout, focus, boxes and buttons work. There is no text yet, and nothing here puts pixels on a screen.

## Build

Needs Zig 0.17.1 and nothing else.

| Command | |
|---|---|
| `zig build run` | clicks a button without a window, and prints what it would draw |
| `zig build test` | unit tests |

- [docs/LAYOUT.md](docs/LAYOUT.md): code organization, how a frame flows, and the order of work
- [PROJECT_STANDARDS.md](PROJECT_STANDARDS.md): naming, layout and the other conventions
