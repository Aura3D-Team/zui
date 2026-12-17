//! The model of an editable text: content, selection, undo and composition. No drawing and no widget.
//!
//! Contents
//! - The text, the selection (anchor + caret) and the affinity.
//! - Operations: insert, delete backward and forward, move by grapheme, word, line, or to the start and end. Each can
//!   extend the selection.
//! - Undo and redo. Typing a word is one step: group edits until the user pauses, moves the caret or types a space.
//! - Composition: temporary text from the input method, drawn underlined. It enters the undo list only when committed.
//!
//! Design
//! - Start with `std.ArrayList(u8)`. It is fast enough for form fields and for documents up to a few hundred kilobytes.
//! - A code editor needs a piece table or a rope. Keep the interface in terms of byte ranges, so the storage can change
//!   later.
//!
//! Watch out
//! - Every position is a byte offset on a grapheme border. Assert it in debug builds.
//! - Remove line breaks when pasting into a single-line field, and validate the UTF-8.
//!
//! In Aura3D (C++ 0.13)
//! - Inside `TextField` in `engine/include/aura/UI/Widgets/Controls.h`.
//!
//! Tools
//! - std: `std.ArrayList.replaceRange` does insert and delete in one call. `std.testing.fuzz`: random edits, then undo
//!   everything, and compare with the start.
//!
//! Links
//! - Text editing is harder than it looks: https://lord.io/text-editing-hates-you-too/
//! - Data structures for text: https://code.visualstudio.com/blogs/2018/03/23/text-buffer-reimplementation
