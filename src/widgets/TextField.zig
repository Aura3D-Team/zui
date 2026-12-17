//! Edits text, on one line or several. The hardest widget here: write it last.
//!
//! - Wraps `text/Edit.zig` (the model) and `text/Paragraph.zig` (the picture). Only events and painting live here.
//! - Properties: `text`, `placeholder`, `multiline`, `read_only`, `max_bytes`, `password`. Signals: `changed`,
//!   `submitted`.
//! - Mouse: click, double click for a word, triple click for a line, drag to select, and scroll at the edges.
//! - Keys: the usual moves and edits, clipboard, undo and redo.
//! - The caret blinks, stays solid while typing, and stops blinking after a while so the app can sleep.
//! - Set `Widget.caret` on every move. It turns on the text input of the system and tells it where to open.
//!
//! Watch out
//! - A password field must not copy to the clipboard, and must not give its content to accessibility.
//!
//! In Aura3D (C++ 0.13)
//! - `TextField` in `engine/include/aura/UI/Widgets/Controls.h`.
//!
//! Links
//! - Keyboard behavior: https://www.w3.org/WAI/ARIA/apg/practices/keyboard-interface/
//! - Role and states: https://www.w3.org/TR/wai-aria-1.2/#textbox
