//! Where widgets go: what one may ask for (`Spec`), and how a row or column shares its space (`flex`).

pub const spec = @import("layout/spec.zig");
pub const flex = @import("layout/flex.zig");

pub const Alignment = spec.Alignment;
pub const Length = spec.Length;
pub const Spec = spec.Spec;
