# zui code organization

This doc sets the direction for how code inside zui is organized. It is a map, not an implementation. Names follow [PROJECT_STANDARDS.md](../PROJECT_STANDARDS.md): `PascalCase.zig` is a type, `snake_case.zig` is a namespace.

Every file in the tree below already exists. It holds only comments: what belongs in it, the current way to do it, common mistakes, useful libraries and official links. Read a file's notes, then write the code under them.

## Where zui sits

```
app ── events ──> zui ── draw list ──> Renderer (an interface)
                   │                       ▲ implemented by a module in the Aura3D framework, through zender
                   └── Host (an interface): clipboard, cursor, text input
```

zui imports no GPU API, no window library and nothing of ours. The app passes in two small interfaces, `Renderer` and `Host`. Tests pass in fakes.

## The model: retained

The tree is built once. After that, the app changes properties, and only what changed is measured, recorded and drawn again. An idle interface uses no CPU. AuraUI worked this way, and zui keeps it.

One frame:

```
event(e)  ->  update(dt)  ->  needsDraw()?  ->  paint()  ->  Renderer.draw(list)
              animations       no: sleep         records the draw list
              layout if dirty                    only when dirty
```

Layout has two passes. `measure(constraints)` asks each widget how big it wants to be, `arrange(rect)` tells it what it got.

## Tree

```
build.zig               # comments: module and options
src/
  root.zig              # public face: re-exports
  main.zig              # scratch exe: prints a draw list

  Ui.zig                # owns the tree, input state and the frame
  Widget.zig            # base struct and behavior table
  Overlay.zig           # menus, tooltips, dialogs: the layer on top
  Theme.zig             # palette, metrics, styles per state
  Renderer.zig          # interface: what draws the list
  Host.zig              # interface: clipboard, cursor, text input

  geometry.zig          # Point, Size, Rect, Thickness, Corners
  color.zig             # linear, premultiplied; sRGB and Oklab conversions
  event.zig             # pointer, wheel, key, text, composition
  signal.zig            # Signal(Args)
  property.zig          # Property(T)
  animation.zig         # tweens, easing, springs
  accessibility.zig     # roles and the tree for screen readers

  layout.zig            # re-exports layout/
  layout/
    spec.zig            # Length, Constraints, Alignment, Spec
    flex.zig            # rows and columns
    grid.zig

  draw.zig              # re-exports draw/
  draw/
    List.zig            # commands in paint order
    Packed.zig          # the same list as an array for the GPU

  text.zig              # re-exports text/
  text/
    Font.zig            # files, metrics, fallback
    Shaper.zig          # string -> glyphs
    segment.zig         # characters, words, line breaks, direction
    Paragraph.zig       # lines, carets, selection
    GlyphCache.zig      # atlas first, curves on the GPU later
    Edit.zig            # editing model with undo

  input.zig             # re-exports input/
  input/
    hit_test.zig
    Focus.zig
    Gesture.zig         # click, drag, fling
    shortcut.zig

  widgets.zig           # re-exports widgets/
  widgets/
    Label.zig  Image.zig  Separator.zig
    Button.zig  CheckBox.zig  RadioGroup.zig  Slider.zig  ProgressBar.zig
    TextField.zig  Selectable.zig
    Box.zig  Grid.zig  Stack.zig  ScrollView.zig  VirtualList.zig
    Menu.zig  Dropdown.zig  Tooltip.zig  TabView.zig  Disclosure.zig
    WindowFrame.zig

tests/                  # none of them needs a GPU or a window
  layout_cases.zig      # tables of sizes and expected rectangles
  draw_golden.zig       # draw lists as text
  interaction.zig       # events in, signals out
```

**Names must differ by more than case.** Windows and macOS treat `Widget.zig` and `widget.zig` as the same file. That is why the namespace is `widgets.zig` and the main type is `Ui.zig`, not `Root.zig`.

## Layering inside zui

Imports only point downward.

```
widgets/*
  └─ Overlay ── Ui
       └─ Widget ── input (hit_test, Focus, Gesture, shortcut)
            ├─ Theme ── animation
            ├─ layout (flex, grid -> spec)
            ├─ draw (Packed -> List)
            ├─ text (Edit; GlyphCache; Paragraph -> Shaper, segment -> Font)
            ├─ Renderer, Host, accessibility
            └─ property -> signal
                 └─ event, color, geometry
```

`Ui` and `Widget` point at each other through pointers, because a widget must be able to say "I am dirty". Keep that as the only cycle.

## Design rules specific to zui

1. **No GPU, no window, no clock.** Everything comes in as an argument or through `Renderer` and `Host`.
2. **A widget never sees a vertex.** It writes rectangles, text and images into `draw.List`.
3. **`draw/Packed.zig` is a contract.** A shader in the framework reads it. Change it on purpose, with a size check.
4. **Logical pixels everywhere.** The scale factor is applied once, in `Packed`.
5. **Linear, premultiplied colors.** Convert at the border.
6. **Text is bytes plus clusters.** Never count characters to find a position.
7. **Accessibility from the first widget.** Each one fills in its role and label.
8. **Composition.** A button contains a label. New looks come from the theme, new behavior from a new widget.
9. **No allocation in a steady frame.** Lists keep their capacity.

## Setup: what to write first

`build.zig` holds only comments. There is no `build.zig.zon` yet, because its fingerprint must be generated:

```sh
zig init --minimal     # writes build.zig.zon, keeps the existing build.zig
```

Then write `build.zig` from its notes, with `build.zig` in zvkpu as the model.

## Suggested order

zui needs no GPU until step 6, so it can grow in parallel with zvkpu.

1. `geometry`, `color`, `signal`, `property`: small, independent, easy to test.
2. `layout/spec` and `layout/flex`, with `tests/layout_cases.zig`.
3. `Widget`, `Ui`, `draw/List`, `widgets/Box`: the first draw list, checked by `tests/draw_golden.zig`.
4. `event`, `input/hit_test`, `input/Focus`, `widgets/Button`, with `tests/interaction.zig`.
5. `text/Font`, the simple `Shaper`, `Paragraph`, `GlyphCache` as an atlas, `widgets/Label`.
6. `draw/Packed`, and the framework module that draws it through zender. The first pixels.
7. `Theme`, the simple controls, `ScrollView`, then `Overlay` with menus and dropdowns.
8. `text/segment`, `text/Edit`, `TextField`. The largest step.
9. HarfBuzz, input methods, the accessibility bridge, GPU curves for glyphs.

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
| `UIView.h` | the framework | it connects a window and a renderer, so it is not zui's job |
| `Widget.h` | `Widget.zig` | virtual functions become a table; `WidgetRef` becomes clean-up on removal |
| `Core/Signal.h`, `Property.h` | `signal.zig`, `property.zig` | lambdas become function + context |
| `Core/Geometry.h` | `geometry.zig` | |
| `Core/Event.h` | `event.zig` | adds text composition |
| `Core/Theme.h` | `Theme.zig` | can be loaded from `.zon` |
| `Core/Animation.h` | `animation.zig` | adds springs |
| `Core/Clipboard.h`, `Backend/WindowClipboard.h` | `Host.zig` | |
| `Core/Icon.h` | an `image` command, or an icon font | |
| `Core/Accessibility.h` | `accessibility.zig` | |
| `Core/DrawList.h` | `draw/List.zig` | `TextureHandle` becomes a plain `TextureId`; adds shadows |
| `Backend/DrawListRenderer.h` | `draw/Packed.zig` + the framework | nine-slice corners from the atlas become a distance function in the shader |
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
