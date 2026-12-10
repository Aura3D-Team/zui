//! Build script for zui. Comments only for now: `zig build` fails until you write `pub fn build`.
//!
//! Model to follow: `build.zig` in the zvkpu repository. It already has the module, the scratch executable and the
//! test step.
//!
//! Steps
//! 1. Run `zig init --minimal` here. It writes `build.zig.zon` with a fresh fingerprint and keeps this file.
//! 2. `b.addModule("zui", ...)` with `src/root.zig`.
//! 3. `-Dharfbuzz` (default true): when off, only the simple shaper is built and zui needs no C code.
//! 4. Steps: `run`, and `test`, which needs no GPU and no window.
//!
//! zui never depends on zender, zvkpu or a window library. If one of them shows up here, something is in the wrong place.
//!
//! Tools
//! - uucode or zg for Unicode data. Both declare Zig 0.17.
//! - harfbuzz and freetype, as packaged by allyourcodebase. They declare Zig 0.15.2, so build them once on 0.17 before
//!   you rely on them, and pin the commit that works.
//!
//! Links
//! - Build system: https://ziglang.org/learn/build-system/
//! - Zig 0.17 changes: https://ziglang.org/download/0.17.0/release-notes.html
