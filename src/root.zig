//! The public face of zui. Consumers write `const zui = @import("zui");` and see only what is listed here.
//!
//! What belongs here
//! - `Ui`, `Widget`, `Theme`, `Renderer`, `Host`.
//! - The namespaces `widgets`, `layout`, `draw`, `text` and `input`.
//! - A `test` block with `std.testing.refAllDecls(@This());`.
//!
//! Links
//! - Map of the project: docs/LAYOUT.md
//! - Zig language reference: https://ziglang.org/documentation/0.17.0/
