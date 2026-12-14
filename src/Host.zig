//! What zui asks the window system for. The app implements it, and every function is optional.
//!
//! Functions, as a pointer + table struct
//! - `clipboardGet` and `clipboardSet`.
//! - `setCursor(shape)`: arrow, text, hand, resize directions.
//! - `setTextInput(?Rect)`: turns the input method on and says where the caret is. The candidate window then opens in the right
//!   place, and on Android the keyboard appears.
//! - `openUrl`, `requestRedraw`.
//!
//! Include `Host.none` for tests: an in-memory clipboard, and nothing else.
//!
//! Watch out
//! - On Wayland, reading the clipboard is asynchronous. Let `clipboardGet` answer later through an event.
//!
//! In Aura3D (C++ 0.13)
//! - `engine/include/aura/UI/Core/Clipboard.h` (`IClipboard`, `MemoryClipboard` for tests) and
//!   `Backend/WindowClipboard.h`. Cursors and IME come straight from libwma in C++; an interface here keeps zui free of
//!   a window library.
//!
//! Tools
//! - zglfw or SDL on the app's side. GLFW (3.5) documents no input method support. Choose SDL3 when the app needs Chinese, Japanese or
//!   Korean text. https://github.com/castholm/SDL
//!
//! Links
//! - SDL3 text input: https://wiki.libsdl.org/SDL3/SDL_StartTextInput
//! - GLFW clipboard and cursors: https://www.glfw.org/docs/latest/input_guide.html
