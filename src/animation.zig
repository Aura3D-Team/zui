//! Values that change over time: tweens, easing curves and springs.
//!
//! Design
//! - `Tween`: from, to, duration, easing. For fades and simple moves.
//! - `Spring`: position, velocity, stiffness, damping. Best for anything the user can interrupt: a new target keeps the
//!   current speed, so the motion never jumps.
//! - `Ui` owns the list of running animations and steps them in `update`. While the list is empty, the app may sleep.
//!
//! Watch out
//! - Use the delta time, never "per frame" amounts. Screens run at 60, 120 or 240 Hz.
//! - Clamp a very large delta, for example after the laptop wakes up.
//! - Respect the system's "reduce motion" setting with a theme flag that makes every duration zero.
//!
//! In Aura3D (C++ 0.13)
//! - `engine/include/aura/UI/Core/Animation.h`: `Tween` only. Springs are new.
//!
//! Tools
//! - std: `std.math.lerp`.
//!
//! Links
//! - Easing curves: https://www.w3.org/TR/css-easing-2/
//! - Spring math, exact and independent of frame rate: https://www.ryanjuckett.com/damped-springs/
//! - Reduced motion: https://www.w3.org/TR/mediaqueries-5/#prefers-reduced-motion
