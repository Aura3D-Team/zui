# What zui does not do yet

Notes for whoever writes it: how it should work, common mistakes, and what to build on. "Zig" is the version a package declares; none of them was built here, so test one first.

## Screen readers

Every widget has a `role` and a `name`, and nothing reads them. [AccessKit](https://accesskit.dev) has a [C API](https://github.com/AccessKit/accesskit-c) that takes a tree of nodes. The bridge belongs to the host, like the window: zui should hand out the tree as plain data.

## Shaping and Unicode

`text/Paragraph.zig` places one glyph per character, with kerning, and breaks lines after spaces. That is right for Latin, Greek and Cyrillic, and wrong for scripts that join or reorder letters.

- Split text into runs with the same font, script and direction, then shape each run: `shape(text, font, size, direction, script) -> []Glyph`, where a glyph keeps the byte it came from. Carets and selections depend on it. Never compute positions by counting characters.
- Shape once per paragraph and cache it. Only around a line break is it shaped again.
- The caret should move by graphemes: a flag is two code points, a family can be seven.
- "Break at spaces" is wrong for Chinese, Japanese and Thai.

| Library | License | Zig | For |
|---|---|---|---|
| [harfbuzz](https://github.com/allyourcodebase/harfbuzz) | MIT | 0.15.2 | shaping for all scripts |
| [uucode](https://github.com/jacobsandlund/uucode) | MIT | 0.17.0 | graphemes and Unicode tables |
| [zg](https://codeberg.org/atman/zg) | MIT | 0.17.1 | graphemes, words, scripts, normalization |
| [libunibreak](https://github.com/adah1972/libunibreak) | zlib | C | line breaking |
| [SheenBidi](https://github.com/Tehreer/SheenBidi) | Apache-2.0 | C | right-to-left text |

Rules: [graphemes and words](https://www.unicode.org/reports/tr29/), [line breaking](https://www.unicode.org/reports/tr14/), [bidirectional text](https://www.unicode.org/reports/tr9/). [What shaping is](https://harfbuzz.github.io/what-is-harfbuzz.html).

## Input methods

Text arrives composed, as `Event.text`. Showing the composition while it is typed needs an event for it, drawn underlined in `TextField` and kept out of the undo history until it is final.

## Tooltip

A short explanation next to the pointer or the focused widget, on top of `Overlay.zig`.

- Opens after about half a second, and at once when another was visible a moment ago. Also on keyboard focus. Escape closes it.
- Takes no focus and never blocks the pointer. Important information does not belong in it. [Behavior](https://www.w3.org/WAI/ARIA/apg/patterns/tooltip/).

## Virtual list

A list with any number of rows that makes widgets only for the visible ones.

- The app gives `count` and `bind(index, row)`. Rows that leave the view are used again for the ones that enter.
- Fixed row height first: `first = offset / height`. With variable heights, keep the measured ones and an estimate for the rest, and correct the offset when an estimate was wrong, so nothing jumps.
- Focus and selection belong to the index, not to the row widget.

## Golden tests

Build an interface, print its draw list as text with two decimals, and compare it with a saved file: a diff that can be read in a review. For real pixels, [z2d](https://github.com/vancluever/z2d) (MPL-2.0, Zig 0.17.0) rasterizes on the CPU, as a test-only dependency.
