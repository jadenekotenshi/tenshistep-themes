// Brushed steel for TenshiSTEP Metal: the grain in art/grain.png around any colour.
#pragma once
#include <QBrush>
#include <QHash>
#include <QImage>
#include <QPainter>
namespace {
inline QBrush steel(const QColor &c)
{
    static auto *made = new QHash<QRgb, QBrush>;       // never freed: it could outlive the program object
    static const auto *grain = new QImage(QImage(QStringLiteral(":/tenshistep/grain.png")).convertToFormat(QImage::Format_Grayscale8));
    if (grain->isNull()) return c;
    if (made->size() > 64) made->clear();
    QBrush &b = (*made)[c.rgb()];
    if (b.style() == Qt::TexturePattern) return b;
    QImage image(grain->size(), QImage::Format_RGB32);
    const double soft = qBound(.6, c.green() / 179., 1.);      // dark metal shows less of it
    for (int y = 0; y < image.height(); ++y) {
        const uchar *from = grain->constScanLine(y);
        auto *to = reinterpret_cast<QRgb *>(image.scanLine(y));
        for (int x = 0; x < image.width(); ++x) {
            const int d = qRound((from[x] - 128) * soft);
            to[x] = qRgb(qBound(0, c.red() + d, 255), qBound(0, c.green() + d, 255), qBound(0, c.blue() + d, 255));
        }
    }
    b = QBrush(c);                  // still the colour for programs that ask for one
    b.setTextureImage(image);
    return b;
}
} // namespace
