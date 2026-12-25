// TenshiSTEP window decoration: black key-window title bar, miniaturize on the
// left, close on the right, and the three-part resize bar along the bottom.
#include "glyphs.h"
#include <KDecoration3/DecoratedWindow>
#include <KDecoration3/Decoration>
#include <KDecoration3/DecorationButton>
#include <KDecoration3/DecorationButtonGroup>
#include <KDecoration3/DecorationSettings>
#include <KPluginFactory>
#include <QTimer>
using namespace Next;
using namespace KDecoration3;

constexpr int Title = 23, Foot = 9, Corner = 29, Box = 15;

class Button : public DecorationButton
{
    Q_OBJECT
public:
    Button(DecorationButtonType t, Decoration *d, QObject *parent) : DecorationButton(t, d, parent)
    {
        setGeometry(QRectF(0, 0, Box, Box));
        auto w = d->window();
        switch (t) {
        case DecorationButtonType::Minimize:
            setVisible(w->isMinimizeable());
            connect(w, &DecoratedWindow::minimizeableChanged, this, &Button::setVisible);
            break;
        case DecorationButtonType::Maximize:
            setVisible(w->isMaximizeable());
            connect(w, &DecoratedWindow::maximizeableChanged, this, &Button::setVisible);
            break;
        case DecorationButtonType::Close:
            setVisible(w->isCloseable());
            connect(w, &DecoratedWindow::closeableChanged, this, &Button::setVisible);
            break;
        case DecorationButtonType::ContextHelp:
            setVisible(w->providesContextHelp());
            break;
        case DecorationButtonType::ApplicationMenu:
            setVisible(w->hasApplicationMenu());
            connect(w, &DecoratedWindow::hasApplicationMenuChanged, this, &Button::setVisible);
            break;
        default: break;
        }
    }
    static DecorationButton *create(DecorationButtonType t, Decoration *d, QObject *parent)
    {
        return t == DecorationButtonType::Spacer ? nullptr : new Button(t, d, parent);
    }
    void paint(QPainter *p, const QRectF &) override
    {
        if (!isVisible()) return;
        const QRect r = geometry().toAlignedRect();
        if (isPressed() || isChecked()) pushed(p, r);
        else raised(p, r, Light);
        const int x = r.x(), y = r.y();
        switch (type()) {
        case DecorationButtonType::Minimize: glyph(p, x + 2, y + 2, Next::Miniaturize); break;
        case DecorationButtonType::Close: glyph(p, x + 2, y + 2, Next::Close); break;
        case DecorationButtonType::Maximize:
            if (isChecked()) { edge(p, QRect(x + 3, y + 5, 6, 6), Black, Black); edge(p, QRect(x + 5, y + 3, 6, 6), Black, Black); }
            else edge(p, QRect(x + 3, y + 3, 8, 8), Black, Black);
            break;
        case DecorationButtonType::OnAllDesktops: p->fillRect(x + 5, y + 5, 4, 4, Black); break;
        case DecorationButtonType::Shade: p->fillRect(x + 3, y + 4, 8, 2, Black); break;
        case DecorationButtonType::KeepAbove: for (int i = 0; i < 4; ++i) p->fillRect(x + 6 - i, y + 5 + i, 2 + 2 * i, 1, Black); break;
        case DecorationButtonType::KeepBelow: for (int i = 0; i < 4; ++i) p->fillRect(x + 6 - i, y + 8 - i, 2 + 2 * i, 1, Black); break;
        case DecorationButtonType::ContextHelp: { QFont f = p->font(); f.setPixelSize(11); f.setBold(true); p->save(); p->setFont(f); p->setPen(Black); p->drawText(r.adjusted(0, 0, -1, -1), Qt::AlignCenter, QStringLiteral("?")); p->restore(); break; }
        default: for (int i = 0; i < 3; ++i) p->fillRect(x + 3, y + 4 + 3 * i, 8, 1, Black);
        }
    }
};

class TenshiDecoration : public Decoration
{
    Q_OBJECT
public:
    TenshiDecoration(QObject *parent, const QVariantList &args) : Decoration(parent, args) {}
    bool init() override
    {
        auto w = window();
        m_left = new DecorationButtonGroup(DecorationButtonGroup::Position::Left, this, &Button::create);
        m_right = new DecorationButtonGroup(DecorationButtonGroup::Position::Right, this, &Button::create);
        for (auto g : {m_left, m_right}) g->setSpacing(3);
        auto relayout = [this] { layout(); };
        auto repaint = [this] { update(); };
        connect(w, &DecoratedWindow::widthChanged, this, relayout);
        connect(w, &DecoratedWindow::maximizedChanged, this, relayout);
        connect(w, &DecoratedWindow::shadedChanged, this, relayout);
        connect(w, &DecoratedWindow::heightChanged, this, repaint);
        connect(w, &DecoratedWindow::captionChanged, this, repaint);
        connect(w, &DecoratedWindow::activeChanged, this, repaint);
        connect(settings().get(), &DecorationSettings::decorationButtonsLeftChanged, this, [this] { QTimer::singleShot(0, this, &TenshiDecoration::layout); });
        connect(settings().get(), &DecorationSettings::decorationButtonsRightChanged, this, [this] { QTimer::singleShot(0, this, &TenshiDecoration::layout); });
        connect(settings().get(), &DecorationSettings::fontChanged, this, repaint);
        setOpaque(true);
        layout();
        return true;
    }
    void paint(QPainter *p, const QRectF &) override
    {
        const auto w = window();
        const bool key = w->isActive(), max = w->isMaximized();
        const QRect r = rect().toAlignedRect();
        p->save();
        p->setRenderHint(QPainter::Antialiasing, false);
        p->fillRect(r, Black);
        // Title bar
        const QRect t = max ? QRect(r.x(), r.y(), r.width(), Title - 1) : QRect(r.x() + 1, r.y() + 1, r.width() - 2, Title - 2);
        fill(p, t, !key ? Light : Metal ? QColor(0x39, 0x3b, 0x40) : Black);
        edge(p, t, key ? Light : White, Dark);
        // Caption, centred on the window but kept clear of the buttons
        const int lx = m_left->buttons().isEmpty() ? t.left() : int(m_left->geometry().right());
        const int rx = m_right->buttons().isEmpty() ? t.right() : int(m_right->geometry().left());
        QFont f = settings()->font();
        f.setBold(true);
        p->setFont(f);
        p->setPen(key ? White : Black);
        const QRect room(lx + 6, t.top(), rx - lx - 12, t.height());
        const QString s = QFontMetrics(f).elidedText(w->caption(), Qt::ElideRight, room.width());
        QRect c(0, t.top(), QFontMetrics(f).horizontalAdvance(s) + 2, t.height());
        c.moveCenter(QPoint(t.center().x(), t.center().y()));
        if (c.left() < room.left()) c.moveLeft(room.left());
        if (c.right() > room.right()) c.moveRight(room.right());
        p->drawText(c, Qt::AlignCenter | Qt::TextSingleLine, s);
        m_left->paint(p, r);
        m_right->paint(p, r);
        // Resize bar
        if (borderBottom() > 1) {
            // dark line, white line, six rows of grey, black outline
            const QRect b(r.x() + 1, r.bottom() - Foot + 1, r.width() - 2, Foot - 1);
            fill(p, b, Light);
            p->fillRect(b.left(), b.top(), b.width(), 1, Dark);
            p->fillRect(b.left(), b.top() + 1, b.width(), 1, White);
            if (b.width() > Corner * 3)
                for (int x : {r.left() + Corner, r.right() - Corner - 1}) {
                    p->fillRect(x, b.top() + 2, 1, b.height() - 2, Dark);
                    p->fillRect(x + 1, b.top() + 2, 1, b.height() - 2, White);
                }
        }
        p->restore();
    }

private:
    void layout()
    {
        const auto w = window();
        const bool max = w->isMaximized();
        const bool foot = !max && w->isResizeable() && !w->isShaded();
        setBorders(max ? QMarginsF(0, Title - 1, 0, 0) : QMarginsF(1, Title, 1, foot ? Foot : 1));
        setResizeOnlyBorders(max ? QMarginsF() : QMarginsF(4, 0, 4, 2));
        const qreal width = w->width() + borderLeft() + borderRight();
        setTitleBar(QRectF(0, 0, width, borderTop()));
        const qreal y = max ? 3 : 4;
        m_left->setPos(QPointF(4, y));
        m_right->setPos(QPointF(width - 4 - m_right->geometry().width(), y));
        update();
    }
    DecorationButtonGroup *m_left = nullptr, *m_right = nullptr;
};

#ifdef TENSHISTEP_METAL
K_PLUGIN_FACTORY_WITH_JSON(TenshiDecorationFactory, "metal.json", registerPlugin<TenshiDecoration>();)
#else
K_PLUGIN_FACTORY_WITH_JSON(TenshiDecorationFactory, "metadata.json", registerPlugin<TenshiDecoration>();)
#endif
#include "decoration.moc"
