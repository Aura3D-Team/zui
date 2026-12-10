//! The algorithm behind `Row` and `Column`: children along one axis.
//!
//! Steps
//! 1. Measure every child that is not `.fill`.
//! 2. Leftover = available space - their sizes - the gaps.
//! 3. Share the leftover between the `.fill` children by weight.
//! 4. When a child hits its min or max, fix it there and share again with the rest. Repeat until nothing changes.
//! 5. Place the children, and align each on the other axis.
//!
//! Design
//! - Pure functions on slices of numbers: sizes in, positions out. No `Widget` import, so tests are tables of numbers.
//! - Write it once for "main" and "cross" axis. Row and column only swap x and y.
//!
//! Watch out
//! - Step 4 is the part that simple versions skip. Without it, children overflow.
//!
//! Tools
//! - clay (zlib, C) and its Zig bindings: a complete and fast layout in one header. Read how it distributes space.
//!   https://github.com/nicbarker/clay
//! - taffy (MIT, Rust): flexbox and grid with thousands of test cases made from browsers.
//!   https://github.com/DioxusLabs/taffy
//!
//! Links
//! - The flexbox algorithm, step by step: https://www.w3.org/TR/css-flexbox-1/#layout-algorithm
