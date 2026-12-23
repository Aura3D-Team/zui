# zui code organization

How the code inside zui is organized, and why. Names follow [PROJECT_STANDARDS.md](https://github.com/Aura3D-Team/zlinter/blob/main/PROJECT_STANDARDS.md): `PascalCase.zig` is a type, `snake_case.zig` is a namespace.

## Where zui sits

```
window library ── its events, turned into zui.Event ──> zui ── draw.List ──> any renderer
               <── ui.output(): cursor, text input ────
```

zui imports no GPU API, no window library and nothing of ours. Plain data goes in and plain data comes out, so there is no interface to implement. An adapter for SDL, GLFW or anything else is one function from its event to a `zui.Event`, in the app or in the framework.

`handle` returns false for an event the interface had no use for. It then belongs to the app:

```zig
if (!try ui.handle(event)) camera.handle(event);
```

aura3d's examples have both sides to copy: `Painter.zig` draws the list with zender, and `Interface.zig` is an adapter for SDL3.

## The model: retained

The tree is built once. After that, the app changes properties, and only what changed is measured, recorded and drawn again. An idle interface uses no CPU.

One frame:

```
handle(e)  ->  update(dt)  ->  needsDraw()?  ->  paint()  ->  the renderer draws the list
               animations       no: sleep         paints the widgets
               layout                             only when something changed
```

Layout has two passes. `measure(space)` asks each widget how big it wants to be, `arrange(rect)` tells it what it got.

The tree owns its widgets. `remove` takes one out at once and the next `update` frees it, so a callback may remove any widget, also the one that called it.

## Writing a widget

A widget type is a struct with a field named `widget`, an `Options`, and the hooks it needs. The top of `Widget.zig` lists the hooks; what is left out has a default. This one is a square of a color that can be clicked:

```zig
const Swatch = struct {
    widget: zui.Widget,
    color: zui.Color,
    picked: zui.Signal(void),

    pub const Options = struct { color: zui.Color };

    pub fn init(self: *Swatch, ui: *zui.Ui, options: Options) zui.Widget.Error!void {
        self.* = .{ .widget = .init(Swatch, ui), .color = options.color, .picked = .init(ui.allocator) };
    }

    pub fn deinit(self: *Swatch) void {
        self.picked.deinit();
    }

    pub fn measure(_: *Swatch, _: zui.geometry.Size) zui.Widget.Error!zui.geometry.Size {
        return .{ .width = 24, .height = 24 };
    }

    pub fn paint(self: *Swatch, list: *zui.draw.List) zui.Widget.Error!void {
        try list.rect(self.widget.bounds, .{ .fill = self.color, .radii = .all(4) });
    }

    pub fn event(self: *Swatch, what: zui.Widget.Event) bool {
        if (what != .pointer_down) return false;
        self.picked.emit({});
        return true;
    }
};

const swatch = try column.widget.add(Swatch, .{ .color = .hex("#e07a5f") });
```

When a property changes, set `ui.needs_paint`, or `ui.needs_layout` when the size may change with it. A widget that is pressed and focused like a button starts from `widgets/Control.zig`.

## Tree

```
build.zig
src/
  root.zig              # public face: re-exports
  main.zig              # `zig build run`: clicks a button and prints the draw list

  Ui.zig                # owns the tree, input state and the frame
  Widget.zig            # what every widget has, and the hooks of a widget type
  Theme.zig             # a style per part, from a palette
  Overlay.zig           # menus, lists and dialogs in front: placing, closing, focus

  event.zig             # what comes in: pointer, wheel, key, text
  geometry.zig          # Point, Size, Rect, Thickness, Corners
  color.zig             # linear, premultiplied; from hex and sRGB
  signal.zig            # Signal(Args)
  property.zig          # Property(T)
  animation.zig         # Transition
  accessibility.zig     # roles

  layout.zig            # re-exports layout/
  layout/
    spec.zig            # Length, Alignment, Spec
    flex.zig            # how a row or column shares its space

  draw.zig              # re-exports draw/
  draw/
    List.zig            # what goes out: rectangles, glyphs and images in paint order, as the GPU reads them

  input.zig             # re-exports input/
  input/
    hit_test.zig        # which widget is under a point
    Pointer.zig         # hover, capture, double clicks, fingers
    Focus.zig           # the keyboard, and Tab
    Shortcut.zig        # "Ctrl+S"

  text.zig              # re-exports text/
  text/
    Font.zig            # a typeface: metrics, kerning, outlines to coverage
    bitmap_font.zig     # the built-in face, for text without a file
    GlyphCache.zig      # one texture of glyphs for every font and size
    Paragraph.zig       # lines, wrapping, carets, selection
    Edit.zig            # one line being edited: selection, words, undo
    stb.zig             # stb_truetype, compiled from c/

  widgets.zig           # re-exports widgets/
  widgets/
    Control.zig         # what everything clickable shares
    Box.zig  Button.zig  ...   # one file per widget

tests/                  # no GPU and no window needed
  interaction.zig       # events in, signals out: popups, focus, typing, scrolling
```

**Names must differ by more than case.** Windows and macOS treat `Widget.zig` and `widget.zig` as the same file. That is why the namespace is `widgets.zig` and the main type is `Ui.zig`, not `Root.zig`.

## Layering inside zui

Imports only point downward.

```
widgets/* ── Control
  └─ Overlay ── Ui
       └─ Widget ── input (Pointer, Focus -> hit_test; Shortcut)
            ├─ Theme
            ├─ layout (spec, flex)
            ├─ draw (List)
            ├─ text (Edit; GlyphCache, Paragraph -> Font)
            └─ property -> signal
                 └─ event, color, geometry, animation, accessibility
```

`Ui`, `Widget` and `input` know each other, because a widget must be able to say "I am dirty" and to take the focus. Keep that as the only cycle.

## Design rules specific to zui

1. **No GPU, no window, no clock.** Everything comes in as an argument, and times come with the events. What the window should do comes out of `Ui.output`.
2. **A widget never sees a vertex.** It writes rectangles, text and images into `draw.List`.
3. **`draw.List.Instance` is a contract.** A shader reads it. Change it on purpose.
4. **Pixels outside, logical pixels inside.** Events, `resize` and `output` count pixels of the surface, so an adapter never has to know the scale. `Ui` converts on the way in, `draw.List` on the way out.
5. **Linear, premultiplied colors.** Convert at the border.
6. **Text is bytes plus clusters.** Never count characters to find a position.
7. **Accessibility from the first widget.** Each one fills in its role and label.
8. **Composition.** A button contains a label. New looks come from the theme, new behavior from a new widget.
9. **Nothing allocates while nothing changes.** Painting again reuses the lists.

## Lessons

1. **Pack instances small.** One instance per rectangle, glyph or image, and one draw call per run of the same image. Vertices and indices for each quad cost several times the memory.
2. **f16 is exact only up to 2048.** `Instance` keeps positions as f32, and only colors and radii as f16.
3. **Test without a GPU.** The draw list is plain data, so a test can send events and look at it (`tests/interaction.zig`).
4. **Popups need an owner.** A menu whose button is removed has to go with it, and the focus has to go back (`Overlay.zig`).

What is not here yet is in [LATER.md](LATER.md).
