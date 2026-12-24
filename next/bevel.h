// Shared NeXT bevel drawing for the widget style and the window decoration.
// Values follow OPENSTEP 4.2: white / light grey / dark grey / black.
#pragma once
#include <QPainter>
namespace Next {
inline const QColor White(0xff, 0xff, 0xff), Light(0xaa, 0xaa, 0xaa),
    Dark(0x55, 0x55, 0x55), Black(0, 0, 0);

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
    p->fillRect(r, fill);
    edge(p, r, White, Black);
    if (r.width() > 4 && r.height() > 4) {
        p->fillRect(r.left() + 1, r.bottom() - 1, r.width() - 2, 1, Dark);
        p->fillRect(r.right() - 1, r.top() + 1, 1, r.height() - 2, Dark);
    }
}
// A pressed or switched-on button: white, with the shadow moved to the top left.
inline void pushed(QPainter *p, const QRect &r)
{
    p->fillRect(r, White);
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
