// Small control glyphs, one character per pixel, measured from OPENSTEP 4.2.
//   # black   + dark grey   o white   . the control's own colour
#pragma once
#include "bevel.h"
namespace Next {
struct Glyph { int w, h; const char *px; };
inline constexpr Glyph Miniaturize{10, 10,
    "##########"
    "##########"
    "##########"
    "#........#"
    "#........#"
    "#........#"
    "#........#"
    "#........#"
    "#........#"
    "##########"};
inline constexpr Glyph Close{10, 10,
    "#+......+#"
    "+#+....+#+"
    ".+#+..+#+."
    "..+#++#+.."
    "...+##+..."
    "...+##+..."
    "..+#++#+.."
    ".+#+..+#+."
    "+#+....+#+"
    "#+......+#"};
inline constexpr Glyph ArrowUp{9, 9,
    "....+...."
    "....#...."
    "...+#+..."
    "...###..."
    "..+###+.."
    "..#####.."
    ".+#####+."
    ".#######."
    "+#######+"};
inline constexpr Glyph ArrowDown{9, 9,
    "+#######+"
    ".#######."
    ".+#####+."
    "..#####.."
    "..+###+.."
    "...###..."
    "...+#+..."
    "....#...."
    "....+...."};
inline constexpr Glyph Dimple{6, 6,
    ".+###."
    "+#++++"
    "#++..."
    "#+..oo"
    "#+.ooo"
    ".+.oo."};
inline constexpr Glyph Submenu{6, 7,
    ".#+..."
    ".#.++."
    ".#...+"
    ".#...."
    ".#...o"
    ".#.oo."
    ".#o..."};
inline constexpr Glyph RadioOff{15, 15,
    ".....+++++....."
    "...++#####++..."
    "..+##.......+.."
    ".+#+..........."
    ".+#............"
    "+#............o"
    "+#............o"
    "+#............o"
    "+#............o"
    "+#............o"
    ".++..........o."
    ".+...........o."
    "..+.........o.."
    "....o.....oo..."
    ".....ooooo....."};
inline constexpr Glyph RadioOn{15, 15,
    ".....+++++....."
    "...++#####++..."
    "..+##.....+.+.."
    ".+#+..oooo....."
    ".+#.oooooooo..."
    "+#..oooooooo..o"
    "+#.oooooooooo.o"
    "+#.oooooooooo.o"
    "+#.oooooooooo.o"
    "+#.oooooooooo.o"
    ".++.oooooooo.o."
    ".+..oooooooo.o."
    "..+...oooo..o.."
    "....o.....oo..."
    ".....ooooo....."};
inline constexpr Glyph Return{14, 10,
    "..........####"
    "....##....#..."
    "...#++....#..."
    "..#+.+#####..."
    ".#+..........."
    "#+............"
    ".#............"
    "..#..ooooooooo"
    "...#.o........"
    "....#o........"};
inline constexpr Glyph Check{9, 10,
    "........o"
    ".......o#"
    "......o#+"
    "o#...o#+."
    "o#..o#+.."
    "o#+o#+..."
    "o+o#+...."
    "oo#+....."
    "o#+......"
    "#+......."};
inline constexpr Glyph Nub{11, 8,
    "oooooooo#.."
    "o......+#.."
    "o......+#++"
    "o......+#++"
    "o+++++++#++"
    "#########++"
    "..+++++++++"
    "..+++++++++"};

// `ink` replaces black (dark grey when disabled); `lit` replaces white, which
// OPENSTEP turns light grey when the glyph sits on a white, highlighted row.
inline void glyph(QPainter *p, int x, int y, const Glyph &g, const QColor &ink = Black, const QColor &lit = White, bool flip = false)
{
    for (int j = 0; j < g.h; ++j)
        for (int i = 0; i < g.w; ++i) {
            const char c = g.px[j * g.w + i];
            if (c == '.') continue;
            p->fillRect(flip ? x + j : x + i, flip ? y + i : y + j, 1, 1, c == '#' ? ink : c == '+' ? Dark : lit);
        }
}
} // namespace Next
