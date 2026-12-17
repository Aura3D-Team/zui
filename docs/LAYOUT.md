# zui code organization

This doc is the map of the code inside zui. Names follow [PROJECT_STANDARDS.md](../PROJECT_STANDARDS.md): `PascalCase.zig` is a type, `snake_case.zig` is a namespace.

Files marked *notes* in the tree hold only comments: what belongs in them, the current way to do it, common mistakes and links. Read a file's notes, then write the code in their place.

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

A second module, `zui_zender`, will draw the list in a zender pass. It is optional, and an app without the Aura3D framework can use it.

## The model: retained

The tree is built once. After that, the app changes properties, and only what changed is measured, recorded and drawn again. An idle interface uses no CPU. AuraUI worked this way, and zui keeps it.

One frame:

```
handle(e)  ->  update(dt)  ->  needsDraw()?  ->  paint()  ->  the renderer draws the list
               animations       no: sleep         paints the widgets
               layout                             only when something changed
```

Layout has two passes. `measure(space)` asks each widget how big it wants to be, `arrange(rect)` tells it what it got.

The tree owns its widgets. `remove` takes one out at once and the next `update` frees it, so a callback may remove any widget, also the one that called it.

## Tree

```
build.zig
src/
  root.zig              # public face: re-exports
  main.zig              # scratch exe: clicks a button and prints the draw list

  Ui.zig                # owns the tree, input state and the frame
  Widget.zig            # what every widget has, and the hooks of a widget type
  Theme.zig             # a style per part, from a palette
  Overlay.zig           # notes: menus, tooltips, dialogs: the layer on top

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
    grid.zig            # notes

  draw.zig              # re-exports draw/
  draw/
    List.zig            # what goes out: rectangles in paint order, as the GPU reads them

  input.zig             # re-exports input/
  input/
    hit_test.zig        # which widget is under a point
    Pointer.zig         # hover, capture, double clicks, fingers
    Focus.zig           # the keyboard, and Tab
    Shortcut.zig        # "Ctrl+S"
    Gesture.zig         # notes: drag, fling

  text.zig              # notes, like all of text/
  text/
    Font.zig            # files, metrics, fallback
    Shaper.zig          # string -> glyphs
    segment.zig         # characters, words, line breaks, direction
    Paragraph.zig       # lines, carets, selection
    GlyphCache.zig      # atlas first, curves on the GPU later
    Edit.zig            # editing model with undo

  widgets.zig           # re-exports widgets/
  widgets/
    Box.zig  Button.zig
    Control.zig         # what everything clickable shares
    Label.zig  ...      # notes: the other widgets

tests/                  # notes. None of them needs a GPU or a window
  layout_cases.zig      # tables of sizes and expected rectangles
  draw_golden.zig       # draw lists as text
  interaction.zig       # events in, signals out
```

**Names must differ by more than case.** Windows and macOS treat `Widget.zig` and `widget.zig` as the same file. That is why the namespace is `widgets.zig` and the main type is `Ui.zig`, not `Root.zig`.

## Layering inside zui

Imports only point downward.

```
widgets/* ── Control
  └─ Overlay ── Ui
       └─ Widget ── input (Pointer, Focus -> hit_test; Shortcut)
            ├─ Theme
            ├─ layout (spec, flex, grid)
            ├─ draw (List)
            ├─ text (Edit; GlyphCache; Paragraph -> Shaper, segment -> Font)
            └─ property -> signal
                 └─ event, color, geometry, animation, accessibility
```

`Ui`, `Widget` and `input` know each other, because a widget must be able to say "I am dirty" and to take the focus. Keep that as the only cycle.

## Design rules specific to zui

1. **No GPU, no window, no clock.** Everything comes in as an argument, and times come with the events. What the window should do comes out of `Ui.output`.
2. **A widget never sees a vertex.** It writes rectangles, and later text and images, into `draw.List`.
3. **`draw.List.Instance` is a contract.** A shader reads it. Change it on purpose.
4. **Pixels outside, logical pixels inside.** Events, `resize` and `output` count pixels of the surface, so an adapter never has to know the scale. `Ui` converts on the way in, `draw.List` on the way out.
5. **Linear, premultiplied colors.** Convert at the border.
6. **Text is bytes plus clusters.** Never count characters to find a position.
7. **Accessibility from the first widget.** Each one fills in its role and label.
8. **Composition.** A button contains a label. New looks come from the theme, new behavior from a new widget.
9. **No allocation in a steady frame.** Lists keep their capacity.

## Suggested order

1. Done: events, tree, layout, hover, focus, shortcuts, `Box` and `Button`.
2. `zui_zender`: a `Painter` that draws the list in a zender pass. One pipeline, one instanced draw, with corners and borders from a distance function in the shader. The first pixels.
3. `text/Font`, the simple `Shaper`, `Paragraph`, `GlyphCache` as an atlas, `widgets/Label`. `Instance` gets a texture, and `paint` hands out what changed in the atlas.
4. The simple controls, `input/Gesture` and `ScrollView`, then `Overlay` with menus and dropdowns. `Overlay` needs opacity and moving a widget without layout.
5. `text/segment`, `text/Edit`, `TextField`. The largest step. The clipboard comes with it, as data too: `output` asks to read or write it, and pasted text comes in as an event. That also fits Wayland, where the answer comes later.
6. HarfBuzz, input methods, the accessibility bridge, GPU curves for glyphs.

## Libraries and tools

Checked in December 2026. "Zig" is the version the package itself declares. None of them was built here, so test one before you depend on it.

| Library | License | Zig | Use it for |
|---|---|---|---|
| [TrueType](https://codeberg.org/andrewrk/TrueType) | MIT | 0.17.0 | fonts to bitmaps in pure Zig. Not for untrusted fonts, no shaping |
| [uucode](https://github.com/jacobsandlund/uucode) | MIT | 0.17.0 | graphemes and Unicode tables |
| [zg](https://codeberg.org/atman/zg) | MIT | 0.17.1 | graphemes, words, scripts, normalization |
| [harfbuzz](https://github.com/allyourcodebase/harfbuzz) | MIT | 0.15.2 | shaping for all scripts. Older Zig version: test it first |
| [freetype](https://github.com/allyourcodebase/freetype) | MIT (FreeType: FTL) | 0.15.2 | better small text, all font formats. The same warning |
| [SheenBidi](https://github.com/Tehreer/SheenBidi) | Apache-2.0 | C | right-to-left text |
| [libunibreak](https://github.com/adah1972/libunibreak) | zlib | C | line breaking |
| [accesskit-c](https://github.com/AccessKit/accesskit-c) | see repository | C | screen readers |
| [z2d](https://github.com/vancluever/z2d) | MPL-2.0 | 0.17.0 | pixel tests on the CPU, test-only |

Start with TrueType and one of uucode or zg. Both are pure Zig, so the first five steps need no C code.

To read, not to depend on: [dvui](https://github.com/david-vanderson/dvui) (Zig, immediate mode), [clay](https://github.com/nicbarker/clay) and [taffy](https://github.com/DioxusLabs/taffy) (layout), and [how Zed draws its interface](https://zed.dev/blog/videogame).

## Where the C++ code goes

Old paths are relative to `engine/include/aura/UI/` in the C++ Aura3D repository. Delete this section when the migration ends.

| C++ | Zig | What changes |
|---|---|---|
| `UIRoot.h` | `Ui.zig`, `input/` | hit testing, focus and gestures get their own files |
| `UIView.h` | the app or the framework | it connects a window and a renderer, so it is not zui's job |
| `Widget.h` | `Widget.zig` | virtual functions become optional hooks; `WidgetRef` is gone, because a removed widget is freed later |
| `Core/Signal.h`, `Property.h` | `signal.zig`, `property.zig` | lambdas become function + context |
| `Core/Geometry.h` | `geometry.zig` | |
| `Core/Event.h` | `event.zig` | its own keys and cursors instead of wma's; text composition comes with `TextField` |
| `Core/Theme.h` | `Theme.zig` | can be loaded from `.zon` |
| `Core/Animation.h` | `animation.zig` | |
| `Core/Clipboard.h`, `Backend/WindowClipboard.h` | `Ui.output` and an event | not written yet |
| `Core/Icon.h` | an `image` command, or an icon font | |
| `Core/Accessibility.h` | `accessibility.zig` | |
| `Core/DrawList.h` | `draw/List.zig` | stores what the GPU reads, so there is no second list |
| `Backend/DrawListRenderer.h` | `zui_zender` | nine-slice corners from the atlas become a distance function in the shader |
| `Layout/Layout.h` | `layout/spec.zig` | |
| `Widgets/Layouts.h` | `widgets/Box`, `Grid`, `Stack`, `ScrollView` + `layout/flex`, `grid` | the math is separate from the widgets |
| `Text/TextEngine.h` | `text/Shaper`, `Paragraph` | |
| `Text/Utf8.h` | `text/segment.zig` | code points become graphemes |
| `Core/AuraFont/FontAtlas.h` (outside `UI/`) | `text/Font`, `GlyphCache` | |
| `Widgets/Controls.h`, `Menus.h`, `Navigation.h`, `Basic.h` | one file per widget | |
| `TextField` in `Widgets/Controls.h` | `text/Edit.zig` + `widgets/TextField.zig` | model and view are separate |
| `Overlay.h` | `Overlay.zig` | |
| `WindowDecoration.h` | `widgets/WindowFrame.zig` | |
| none | `widgets/VirtualList.zig` | new |

## Lessons from Aura3D 0.13

Each file in `src/` has an "In Aura3D (C++ 0.13)" note pointing at the C++ class it replaces.

1. **Pack quads small.** AuraUI moved from `drawBatch` (four vertices and six indices, 168 bytes a quad) to 24-byte instanced quads: one draw call per texture run. Keep `draw/Packed.zig` that compact.
2. **f16 sizes are exact only up to 2048.** A quad larger than 2048 device pixels goes out as two (`draw/Packed.zig`).
3. **Test without a GPU.** The C++ paint and raster tests draw into a renderer that keeps textures in CPU memory (`tests/StubRenderer.h`). `Renderer.zig` as an interface gives zui the same for free.
4. **Drive every widget in a smoke test.** `AuraUIDemo --smoke-test` clicks through the whole gallery headlessly. It once failed because it compared a dropdown's entry count with a constant after the data changed: compare with the data.
