# zui

A retained interface toolkit in Zig. Build a tree of widgets once and change it; only what changed is laid out and painted again, and an idle interface costs nothing. It opens no window and calls no GPU: events go in as plain values, and an array of rectangles, glyphs and images comes out. So it works with any window library and any renderer, and can be tested with neither.

- **Widgets:** `Box`, `Grid`, `Stack`, `ScrollView`, `Label`, `Image`, `Separator`, `Button`, `CheckBox`, `RadioGroup`, `Selectable`, `Slider`, `ProgressBar`, `TextField`, `Dropdown`, `Menu` with submenus, `Disclosure` for headers and trees, `TabView`, `WindowFrame`.
- **Text:** TrueType and OpenType fonts and a built-in face, kerning, wrapping, selection, words, undo, clipboard.
- **Input:** mouse, touch with flings, keyboard focus, shortcuts, popups and dialogs that keep the focus where it belongs.
- **Look:** a theme with a style per part, dark and light, changed while running. Any widget can differ.
- **Scale:** sharp at any display scale and zoom.

Not yet: scripts that join or reorder letters, such as Arabic and Devanagari, and screen readers. See [docs/LATER.md](docs/LATER.md).

## Example

```zig
const zui = @import("zui");

var glyphs: zui.text.GlyphCache = try .init(allocator);
defer glyphs.deinit();
var ui: zui.Ui = .init(allocator, .{ .font = &.builtin, .glyphs = &glyphs });
defer ui.deinit();

const column = try ui.setContent(zui.widgets.Box, .{ .gap = 4, .part = .panel });
const button = try column.widget.add(zui.widgets.Button, .{ .text = "Launch" });
_ = try button.clicked.connect(&app, App.launch); // fn launch(app: *App) void

// Each frame:
ui.resize(width, height, scale);
for (events) |event| if (!try ui.handle(event)) app.handle(event);
try ui.update(delta_seconds);
if (ui.needsDraw()) draw(try ui.paint());
```

What `events` holds is a `zui.Event` per event of the window library, and `draw` takes a `zui.draw.List`. Both exist already, to copy into an app: [aura3d](https://github.com/Aura3D-Team/aura3d)'s `examples/common` has `Interface.zig` for SDL3 and `Painter.zig` for Vulkan and WebGPU, and its `zig build run-ui` shows every widget.

## Use it

```sh
zig fetch --save git+https://github.com/Aura3D-Team/zui
```

```zig
// build.zig
const zui = b.dependency("zui", .{ .target = target, .optimize = optimize });
exe.root_module.addImport("zui", zui.module("zui"));
```

## Build

Needs Zig 0.17.1. Fonts are read by [stb_truetype](https://github.com/nothings/stb), so an app links libc.

| Command | |
|---|---|
| `zig build run` | clicks through an interface without a window, and prints what it would draw |
| `zig build test` | unit tests, and interfaces driven by events |
| `zig build test-leaks` | the tests again, with each allocation failing in turn: nothing may leak or crash |
| `zig build docs` | API documentation, in `zig-out/docs` |
| `zig build lint` | check the code against the standard. `-- --fix` formats it |
| `-Dtarget=x86_64-windows-gnu`, `aarch64-macos`, `wasm32-wasi` | cross-compiles, tests included |
| `-Dtarget=aarch64-linux-android --libc <file>` | the same. The file says where the NDK has its libc: `zig libc` prints an example |

## More

- [docs/LAYOUT.md](docs/LAYOUT.md): how the code is organized, how a frame flows, how to write a widget
- [docs/LATER.md](docs/LATER.md): what is missing, and how to go about it
- [CHANGELOG.md](CHANGELOG.md)
- [PROJECT_STANDARDS.md](https://github.com/Aura3D-Team/zlinter/blob/main/PROJECT_STANDARDS.md): conventions of the code, in zlinter

Licensed under [Apache-2.0](LICENSE).
