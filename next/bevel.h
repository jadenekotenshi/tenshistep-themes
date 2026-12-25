// Shared NeXT bevel drawing for the widget style and the window decoration.
// Values follow OPENSTEP 4.2: white / light grey / dark grey / black.
#pragma once
// Built with TENSHISTEP_METAL, the same code draws brushed steel.
#include <QPainter>
#ifdef TENSHISTEP_METAL
#include "steel.h"
#endif
namespace Next {
#ifdef TENSHISTEP_METAL
inline constexpr bool Metal = true;
inline const QColor Light(0xb0, 0xb3, 0xb8), Lit(0xe9, 0xeb, 0xee);     // Lit: pressed or switched on
#else
inline constexpr bool Metal = false;
inline const QColor Light(0xaa, 0xaa, 0xaa), Lit(0xff, 0xff, 0xff);
#endif
inline const QColor White(0xff, 0xff, 0xff), Dark(0x55, 0x55, 0x55), Black(0, 0, 0);

// The brush for a control or panel of that colour.
inline QBrush face(QPainter *p, const QColor &c)
{
#ifdef TENSHISTEP_METAL
    // Count from the window's corner, not the control's, so the grain runs on from one to the next.
    p->setBrushOrigin(p->deviceTransform().inverted().map(QPointF(0, 0)).toPoint());
    return steel(c);
#else
    Q_UNUSED(p)
    return c;
#endif
}
inline void fill(QPainter *p, const QRect &r, const QColor &c) { p->fillRect(r, face(p, c)); }

inline void edge(QPainter *p, const QRect &r, const QColor &tl, const QColor &br)
{
    if (r.width() < 1 || r.height() < 1) return;
    p->fillRect(r.left(), r.top(), r.width(), 1, tl);
    p->fillRect(r.left(), r.top(), 1, r.height(), tl);
    p->fillRect(r.left(), r.bottom(), r.width(), 1, br);
    p->fillRect(r.right(), r.top(), 1, r.height(), br);
}
inline void raised(QPainter *p, const QRect &r, const QColor &fill)
{
    Next::fill(p, r, fill);
    if (Metal) {
        QLinearGradient sheen(r.topLeft(), r.bottomLeft());
        sheen.setColorAt(0, QColor(255, 255, 255, 46)); sheen.setColorAt(1, QColor(0, 0, 0, 26));
        p->fillRect(r, sheen);
    }
    edge(p, r, White, Black);
    if (r.width() > 4 && r.height() > 4) {
        p->fillRect(r.left() + 1, r.bottom() - 1, r.width() - 2, 1, Dark);
        p->fillRect(r.right() - 1, r.top() + 1, 1, r.height() - 2, Dark);
    }
}
// A pressed or switched-on button: white, with the shadow moved to the top left.
inline void pushed(QPainter *p, const QRect &r)
{
    fill(p, r, Lit);
    edge(p, r, Black, White);
}
inline void sunken(QPainter *p, const QRect &r, const QBrush &fill)
{
    p->fillRect(r, fill);
    edge(p, r, Dark, White);
    if (r.width() > 4 && r.height() > 4)
        edge(p, r.adjusted(1, 1, -1, -1), Black, Light);
}
inline void etched(QPainter *p, const QRect &r)
{
    edge(p, r.adjusted(1, 1, 0, 0), White, White);
    edge(p, r.adjusted(0, 0, -1, -1), Dark, Dark);
}
} // namespace Next
