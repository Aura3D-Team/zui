//! What the app sends in: one tagged union, independent of any window library.
//!
//! Contents
//! - `pointer`: kind (mouse, touch, pen), button, position, pressed / released / moved / cancelled, click count.
//! - `wheel`: delta in pixels or in lines, and whether it comes from a touchpad.
//! - `key`: physical key, logical key, modifiers, repeat.
//! - `text`: typed UTF-8, separate from `key`.
//! - `composition`: text an input method is still editing (Chinese, Japanese, Korean, dead keys).
//! - `focus`, `scale_changed`.
//!
//! Watch out
//! - Shortcuts use the logical key, so Ctrl+Z is in the right place on an AZERTY keyboard. Games use the physical key.
//! - Never build text from key events. Only `text` and `composition` are correct for all languages.
//! - Handle `cancelled`: the system can take a touch away in the middle of a gesture.
//!
//! In Aura3D (C++ 0.13)
//! - `engine/include/aura/UI/Core/Event.h`: `PointerEvent`, `WheelEvent`, `KeyEvent`, `TextEvent`, `Shortcut`. Key
//!   codes come from libwma (`wma::Key`), which ties AuraUI to that library; a zui-owned key enum avoids it.
//!
//! Links
//! - UI Events, the model browsers use: https://www.w3.org/TR/uievents/
//! - Pointer Events: https://www.w3.org/TR/pointerevents3/
//! - Wayland text input: https://wayland.app/protocols/text-input-unstable-v3
