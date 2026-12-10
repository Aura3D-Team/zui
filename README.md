# zui

An optional, retained UI toolkit: you build a widget tree once and change it through properties and signals. zui turns the tree into a draw list and hands it to a renderer that the app provides. It depends on no GPU API and no window library, so it can be tested without either.

> Status: skeleton. Every file exists and explains what to write in it. There is no code yet, so `zig build` fails until `build.zig` is written.

- [docs/LAYOUT.md](docs/LAYOUT.md): code organization, how a frame flows, and the order of work
- [PROJECT_STANDARDS.md](PROJECT_STANDARDS.md): naming, layout and the other conventions
