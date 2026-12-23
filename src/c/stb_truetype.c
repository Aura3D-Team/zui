// stb_truetype, from the Aura3D-Team fork: glyph outlines to coverage.
#define STB_TRUETYPE_IMPLEMENTATION
#include "stb_truetype.h"

// What `stb.FontInfo` in `text/stb.zig` reserves on the Zig side.
_Static_assert(sizeof(stbtt_fontinfo) <= 256, "stb.FontInfo is too small");
_Static_assert(_Alignof(stbtt_fontinfo) <= 8, "stb.FontInfo is not aligned enough");
