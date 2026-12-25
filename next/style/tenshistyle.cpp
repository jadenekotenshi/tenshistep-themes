// TenshiSTEP widget style: OPENSTEP 4.2 controls on top of Fusion.
#include "tenshistyle.h"
#include "glyphs.h"
#include <QAbstractItemView>
#include <QApplication>
#include <QDBusConnection>
#include <QEvent>
#include <QHeaderView>
#include <QPainterPath>
#include <QStyleFactory>
#include <QStyleOption>
#include <QWidget>
#include <QStandardPaths>
#include <QtMath>
#include <KColorScheme>
#include <KConfigGroup>
#include <KSharedConfig>
using namespace Next;

namespace {
constexpr const char *Scheme = Metal ? "TenshiSTEPMetal" : "TenshiSTEP", *GreyLists = Metal ? "tenshistep/GreyLists-Metal.colors" : "tenshistep/GreyLists.colors";
constexpr int Bar = 19;  // scroller thickness, with the black line that parts it from the content
constexpr char Tinted[] = "_tenshistep_tinted";
constexpr int Btn = 16;  // scroller button

// The QML item being drawn, if it is one. QML passes the colours of the area around a
// control, so on white even its buttons would come out white.
QObject *qmlItem(const QStyleOption *o)
{
    return o->styleObject && !o->styleObject->isWidgetType() ? o->styleObject : nullptr;
}
QColor face(const QStyleOption *o)
{
    const QColor c = o->palette.color(QPalette::Button);
    // Any other colour was meant, such as the previews on the Colors page.
    return qmlItem(o) && c == QApplication::palette().color(QPalette::Base) ? QApplication::palette().color(QPalette::Button) : c;
}
// The background of a text field.
QBrush paper(const QStyleOption *o)
{
    QObject *item = qmlItem(o);
    if (!item) return o->palette.brush(QPalette::Base);
    const QPalette app = QApplication::palette();
    auto field = item->property("control").value<QObject *>();
    if (field && !field->property("selectionColor").isValid()) field = field->property("contentItem").value<QObject *>();   // spin and combo boxes
    if (!(o->state & QStyle::State_Enabled) || (field && field->property("readOnly").toBool())) return app.brush(QPalette::Window);
    // Where lists select in white, a white field needs the grey text selection back.
    if (field && field->property("selectionColor").value<QColor>() == app.color(QPalette::Base))
        QMetaObject::invokeMethod(field, [field, c = app.color(QPalette::Highlight)] { field->setProperty("selectionColor", c); }, Qt::QueuedConnection);
    return app.brush(QPalette::Base);
}
using Next::face;
bool on(const QStyleOption *o, QStyle::StateFlag f) { return o->state & f; }

void triangle(QPainter *p, const QRect &r, Qt::ArrowType a, const QColor &c, int s = 4)
{
    const QPointF m = QRectF(r).center();
    QPolygonF t;
    switch (a) {
    case Qt::UpArrow:    t << QPointF(m.x() - s, m.y() + s * .75) << QPointF(m.x() + s, m.y() + s * .75) << QPointF(m.x(), m.y() - s); break;
    case Qt::DownArrow:  t << QPointF(m.x() - s, m.y() - s * .75) << QPointF(m.x() + s, m.y() - s * .75) << QPointF(m.x(), m.y() + s); break;
    case Qt::LeftArrow:  t << QPointF(m.x() + s * .75, m.y() - s) << QPointF(m.x() + s * .75, m.y() + s) << QPointF(m.x() - s, m.y()); break;
    default:             t << QPointF(m.x() - s * .75, m.y() - s) << QPointF(m.x() - s * .75, m.y() + s) << QPointF(m.x() + s, m.y()); break;
    }
    p->save();
    p->setRenderHint(QPainter::Antialiasing);
    p->setPen(Qt::NoPen);
    p->setBrush(c);
    p->drawPolygon(t);
    p->restore();
}
// The round dimple in the middle of scroller knobs and splitters.
void dimple(QPainter *p, const QRect &r)
{
    glyph(p, r.x() + (r.width() - Dimple.w) / 2 - 1, r.y() + (r.height() - Dimple.h) / 2 - 1, Dimple);
}
void button(QPainter *p, const QRect &r, bool down, const QColor &f)
{
    if (down) pushed(p, r);
    else raised(p, r, f);
}
void stipple(QPainter *p, const QRect &r)
{
    if (Metal) { fill(p, r, QColor(0x80, 0x82, 0x87)); return; }     // the dither and the grain would flicker together
    p->fillRect(r, Light);
    p->fillRect(r, QBrush(Dark, Qt::Dense4Pattern));
}
// OPENSTEP lists take the window's grey and show the selection in white; only text
// is written on white. Colours come from the active scheme, so others work too.
bool isList(const QWidget *w)
{
    return (qobject_cast<const QAbstractItemView *>(w) && !qobject_cast<const QHeaderView *>(w))
        || w->inherits("KItemListContainer");   // Dolphin's file area
}
// Dolphin paints this part itself, in white, each time its window or pane changes state.
bool isDolphinPaper(const QWidget *w) { return w->inherits("KItemListContainerViewport"); }
// A field opened inside a list would inherit the grey; it keeps the text colours.
bool isFieldInList(const QWidget *w)
{
    if (!w->inherits("QLineEdit") && !w->inherits("QAbstractSpinBox") && !w->inherits("QTextEdit") && !w->inherits("QPlainTextEdit"))
        return false;
    for (auto p = w->parentWidget(); p && !p->isWindow(); p = p->parentWidget())
        if (isList(p)) return true;
    return false;
}
// Names and files are easier to read off a smooth surface, so in metal lists are a flat shade below it.
QColor listGrey(const QPalette &app, QPalette::ColorGroup g = QPalette::Current)
{
    const QColor c = app.color(g, QPalette::Window);
    return Metal ? c.darker(106) : c;
}
void tint(QWidget *w)
{
    const QPalette app = QApplication::palette();
    if (isDolphinPaper(w)) {
        // The inactive half of a split view arrives as see-through white, which would
        // vanish on grey: show it a shade darker.
        QPalette pal = w->palette();
        const QColor now = pal.color(QPalette::Base), grey = listGrey(app);
        const QColor want = now.alpha() < 255 ? grey.darker(112) : grey;
        if (now == grey || now == grey.darker(112)) return;
        pal.setColor(QPalette::Base, want);
        w->setPalette(pal);
        return;
    }
    const bool list = isList(w);
    QPalette pal;      // only the roles set here override what the widget inherits
    for (auto g : {QPalette::Active, QPalette::Inactive, QPalette::Disabled}) {
        const QColor paper = app.color(g, QPalette::Base), grey = listGrey(app, g);
        pal.setColor(g, QPalette::Base, list ? grey : paper);
        pal.setColor(g, QPalette::AlternateBase, list ? grey : app.color(g, QPalette::AlternateBase));
        pal.setColor(g, QPalette::Highlight, list ? paper : app.color(g, QPalette::Highlight));
        pal.setColor(g, QPalette::HighlightedText, app.color(g, list ? QPalette::Text : QPalette::HighlightedText));
    }
    w->setPalette(pal);
}
void knob(QPainter *p, const QRect &r, const QColor &f)
{
    raised(p, r, f);
    if (r.width() >= 12 && r.height() >= 12) dimple(p, r);
}
} // namespace

// System Settings is written in QML, whose lists take the scheme's one "view" colour, the
// same as text. Give that program alone a copy of the scheme with grey lists.
static const char SchemePath[] = "KDE_COLOR_SCHEME_PATH";
static KSharedConfigPtr globals() { return KSharedConfig::openConfig(QStringLiteral("kdeglobals")); }
static bool ourScheme() { return globals()->group(QStringLiteral("General")).readEntry("ColorScheme") == QLatin1String(Scheme); }
static QString greyLists() { return QStandardPaths::locate(QStandardPaths::GenericDataLocation, QLatin1String(GreyLists)); }

TenshiStyle::TenshiStyle() : QProxyStyle(QStyleFactory::create(QStringLiteral("Fusion")))
{
    if (QCoreApplication::applicationName() != QLatin1String("systemsettings") || greyLists().isEmpty()) return;
    if (ourScheme() && qApp->property(SchemePath).toString().isEmpty()) qApp->setProperty(SchemePath, greyLists());
    QDBusConnection::sessionBus().connect(QString(), QStringLiteral("/KGlobalSettings"), QStringLiteral("org.kde.KGlobalSettings"),
                                          QStringLiteral("notifyChange"), this, SLOT(globalSettingsChanged(int,int)));
}

// Programs with a scheme of their own ignore a change of the global one, so follow it here.
void TenshiStyle::globalSettingsChanged(int type, int)
{
    if (type != 0) return;     // 0 is the palette
    globals()->reparseConfiguration();
    qApp->setProperty(SchemePath, ourScheme() ? greyLists() : QString());
    qApp->setPalette(KColorScheme::createApplicationPalette(globals()));
    // Qt says nothing if the widget colours came out the same, but the lists still differ.
    QEvent changed(QEvent::ApplicationPaletteChange);
    QCoreApplication::sendEvent(qApp, &changed);
}

QPalette TenshiStyle::standardPalette() const
{
    QPalette pal(Black, Light, White, Dark, QColor(0x80, 0x80, 0x80), Black, White, White, Light);
    pal.setColor(QPalette::Highlight, Light);
    pal.setColor(QPalette::HighlightedText, Black);
    pal.setColor(QPalette::AlternateBase, QColor(0xf0, 0xf0, 0xf0));
    pal.setColor(QPalette::ToolTipBase, White);
    pal.setColor(QPalette::ToolTipText, Black);
    pal.setColor(QPalette::Shadow, Black);
    for (auto r : {QPalette::WindowText, QPalette::Text, QPalette::ButtonText})
        pal.setColor(QPalette::Disabled, r, Dark);
    return pal;
}
void TenshiStyle::polish(QPalette &pal)
{
    pal.setColor(QPalette::Shadow, Black);
#ifdef TENSHISTEP_METAL
    for (auto g : {QPalette::Active, QPalette::Inactive, QPalette::Disabled})
        pal.setBrush(g, QPalette::Window, steel(pal.color(g, QPalette::Window)));
#endif
}

void TenshiStyle::polish(QWidget *w)
{
    QProxyStyle::polish(w);
    // Leave widgets alone whose program chose colours for them.
    if (isDolphinPaper(w) || (!w->testAttribute(Qt::WA_SetPalette) && (isList(w) || isFieldInList(w)))) {
        w->setProperty(Tinted, true);
        tint(w);
        w->installEventFilter(this);
    }
    if (w->inherits("QAbstractButton") || w->inherits("QComboBox") || w->inherits("QHeaderView"))
        w->setAttribute(Qt::WA_Hover, true);
}

void TenshiStyle::unpolish(QWidget *w)
{
    if (w->property(Tinted).toBool()) {
        w->removeEventFilter(this);
        w->setProperty(Tinted, QVariant());
        w->setPalette(QPalette());
    }
    QProxyStyle::unpolish(w);
}

bool TenshiStyle::eventFilter(QObject *o, QEvent *e)
{
    // The scheme changed while the program runs. tint() sets nothing new the second
    // time round, so the event it causes itself ends here.
    if (e->type() == QEvent::PaletteChange || e->type() == QEvent::ApplicationPaletteChange)
        if (auto w = qobject_cast<QWidget *>(o)) tint(w);
    return QProxyStyle::eventFilter(o, e);
}

int TenshiStyle::pixelMetric(PixelMetric m, const QStyleOption *o, const QWidget *w) const
{
    switch (m) {
    case PM_ScrollBarExtent: return Bar;
    case PM_ScrollBarSliderMin: return 16;
    case PM_ScrollView_ScrollBarSpacing: return 0;
    case PM_ScrollView_ScrollBarOverlap: return 0;
    case PM_IndicatorWidth: case PM_IndicatorHeight:
    case PM_ExclusiveIndicatorWidth: case PM_ExclusiveIndicatorHeight: return 15;
    case PM_DefaultFrameWidth: case PM_ComboBoxFrameWidth: case PM_SpinBoxFrameWidth: return 2;
    case PM_ButtonShiftHorizontal: case PM_ButtonShiftVertical: return 1;
    case PM_ButtonDefaultIndicator: return 0;
    case PM_ButtonMargin: return 8;
    case PM_SliderThickness: case PM_SliderControlThickness: return 18;
    case PM_SliderLength: return 26;
    case PM_SplitterWidth:
        // Dolphin sizes its floating status text from this metric; a NeXT-wide splitter cuts the text off.
        return w && w->inherits("DolphinStatusBar") ? 1 : 9;
    case PM_MenuPanelWidth: return 1;
    case PM_MenuHMargin: case PM_MenuVMargin: return 0;
    case PM_MenuBarPanelWidth: return 0;
    case PM_MenuBarItemSpacing: return 0;
    case PM_TabBarTabShiftVertical: case PM_TabBarTabShiftHorizontal: return 0;
    case PM_TabBarTabHSpace: return 34;
    case PM_TabBarTabOverlap: return 6;
    case PM_ToolBarFrameWidth: return 2;
    // Breeze's spacing, which KDE programs are laid out for.
    case PM_LayoutLeftMargin: case PM_LayoutTopMargin: case PM_LayoutRightMargin: case PM_LayoutBottomMargin:
        return w && w->isWindow() ? 10 : 6;
    case PM_LayoutHorizontalSpacing: case PM_LayoutVerticalSpacing: return 6;
    default: return QProxyStyle::pixelMetric(m, o, w);
    }
}

int TenshiStyle::styleHint(StyleHint h, const QStyleOption *o, const QWidget *w, QStyleHintReturn *d) const
{
    switch (h) {
    case SH_EtchDisabledText: return 0;
    case SH_ScrollBar_Transient: return 0;
    case SH_ScrollBar_MiddleClickAbsolutePosition: return 1;
    case SH_ComboBox_Popup: return 1;       // NeXT pop-up lists open over the button
    case SH_Menu_MouseTracking: case SH_MenuBar_MouseTracking: return 1;
    case SH_Widget_Animate: case SH_Widget_Animation_Duration: return 0;
    case SH_TabBar_Alignment: return Qt::AlignLeft;
    case SH_ItemView_ShowDecorationSelected: return 1;
    case SH_DialogButtonBox_ButtonsHaveIcons: return 0;
    case SH_UnderlineShortcut: return 0;
    default: return QProxyStyle::styleHint(h, o, w, d);
    }
}

QSize TenshiStyle::sizeFromContents(ContentsType t, const QStyleOption *o, const QSize &s, const QWidget *w) const
{
    QSize r = QProxyStyle::sizeFromContents(t, o, s, w);
    switch (t) {
    case CT_PushButton:
        r.setHeight(qMax(s.height() + 7, 24));
        if (auto b = qstyleoption_cast<const QStyleOptionButton *>(o))
            if (b->features & QStyleOptionButton::DefaultButton) r.rwidth() += 18;
        break;
    case CT_ComboBox: {
        auto cb = qstyleoption_cast<const QStyleOptionComboBox *>(o);
        r.setHeight(cb && !cb->editable ? qMax(s.height() + 1, 20) : qMax(r.height(), 22));
        r.rwidth() += 8;
        break;
    }
    case CT_LineEdit: case CT_SpinBox: r.setHeight(qMax(r.height(), 22)); break;
    case CT_MenuItem:
        if (auto m = qstyleoption_cast<const QStyleOptionMenuItem *>(o)) {
            if (m->menuItemType == QStyleOptionMenuItem::Separator) return QSize(r.width(), 4);
            int width = m->fontMetrics.horizontalAdvance(m->text.section(QLatin1Char('\t'), 0, 0)) + 30;
            const int icon = qMax(m->maxIconWidth, 0);
            if (m->menuHasCheckableItems || icon) width += qMax(icon, 18) + 4;
            if (m->text.contains(QLatin1Char('\t'))) width += m->reservedShortcutWidth + 14;
            return QSize(width, qMax(m->fontMetrics.height() + 3, 20));
        }
        break;
    case CT_MenuBarItem: r.setHeight(qMax(r.height(), 22)); break;
    case CT_HeaderSection: r.setHeight(qMax(r.height(), 20)); break;
    default: break;
    }
    return r;
}

QRect TenshiStyle::subControlRect(ComplexControl c, const QStyleOptionComplex *o, SubControl s, const QWidget *w) const
{
    const QRect r = o->rect;
    if (c == CC_ScrollBar) {
        auto sb = qstyleoption_cast<const QStyleOptionSlider *>(o);
        if (!sb) return {};
        const bool h = sb->orientation == Qt::Horizontal;
        const int len = h ? r.width() : r.height();
        // Both arrow buttons sit together: bottom of vertical, left of horizontal scrollers.
        const bool room = len > 2 * (Btn + 1) + 24;
        const int bs = room ? 2 * (Btn + 1) + 1 : 1;
        const int gs = h ? bs : 1, gl = len - bs - 1;
        auto mk = [&](int pos, int size) {
            // The black line takes the first row, or the column on the content's side.
            return h ? QRect(r.x() + pos, r.y() + 2, size, Btn)
                     : QRect(r.x() + (o->direction == Qt::RightToLeft ? 1 : 2), r.y() + pos, Btn, size);
        };
        const int range = sb->maximum - sb->minimum;
        int kl = gl;
        if (range > 0)
            kl = qBound(qMin(16, gl), int(qint64(gl) * sb->pageStep / (qint64(range) + sb->pageStep)), gl);
        const int kp = gs + sliderPositionFromValue(sb->minimum, sb->maximum, sb->sliderPosition, gl - kl, sb->upsideDown);
        QRect out;
        switch (s) {
        case SC_ScrollBarSubLine: out = room ? mk(h ? 1 : len - 2 * (Btn + 1), Btn) : QRect(); break;
        case SC_ScrollBarAddLine: out = room ? mk(h ? Btn + 2 : len - (Btn + 1), Btn) : QRect(); break;
        case SC_ScrollBarGroove: out = mk(gs, gl); break;
        case SC_ScrollBarSlider: out = mk(kp, kl); break;
        case SC_ScrollBarSubPage: out = mk(gs, kp - gs); break;
        case SC_ScrollBarAddPage: out = mk(kp + kl, gs + gl - kp - kl); break;
        default: break;
        }
        return out;
    }
    if (c == CC_ComboBox) {
        switch (s) {
        case SC_ComboBoxFrame: return r;
        case SC_ComboBoxArrow: return visualRect(o->direction, r, QRect(r.right() - 20, r.y(), 21, r.height()));
        case SC_ComboBoxEditField: return visualRect(o->direction, r, r.adjusted(5, 2, -22, -2));
        default: return r;
        }
    }
    if (c == CC_SpinBox) {
        const int bw = 17, x = r.right() - bw - 1, half = (r.height() - 4) / 2;
        switch (s) {
        case SC_SpinBoxUp: return visualRect(o->direction, r, QRect(x, r.y() + 2, bw, half));
        case SC_SpinBoxDown: return visualRect(o->direction, r, QRect(x, r.y() + 2 + half, bw, r.height() - 4 - half));
        case SC_SpinBoxEditField: return visualRect(o->direction, r, r.adjusted(3, 2, -bw - 3, -2));
        default: return r;
        }
    }
    if (c == CC_GroupBox) {
        // The title sits in the middle of the top line and interrupts it.
        if (auto g = qstyleoption_cast<const QStyleOptionGroupBox *>(o)) {
            const bool box = o->subControls & SC_GroupBoxCheckBox;
            const int th = g->text.isEmpty() ? 0 : g->fontMetrics.height(), top = qMax(th, box ? 15 : 0);
            const int tw = g->text.isEmpty() ? 0 : g->fontMetrics.size(Qt::TextShowMnemonic, g->text).width() + 2;
            const int total = tw + (box ? 15 + (tw ? 5 : 0) : 0);
            const int x = r.x() + qMax(6, (r.width() - total) / 2);
            switch (s) {
            case SC_GroupBoxFrame: return r.adjusted(0, top / 2, 0, 0);
            case SC_GroupBoxContents: return r.adjusted(2, top ? top + 1 : 2, -2, -2);
            case SC_GroupBoxCheckBox: return visualRect(o->direction, r, QRect(x, r.y() + (top - 15) / 2, 15, 15));
            case SC_GroupBoxLabel: return visualRect(o->direction, r, QRect(x + (box ? 20 : 0), r.y() + (top - th) / 2, tw, th));
            default: break;
            }
        }
    }
    if (c == CC_Slider) {
        auto sl = qstyleoption_cast<const QStyleOptionSlider *>(o);
        if (!sl) return {};
        const bool h = sl->orientation == Qt::Horizontal;
        const QRect g = h ? QRect(r.x(), r.y() + (r.height() - 18) / 2, r.width(), 18)
                          : QRect(r.x() + (r.width() - 18) / 2, r.y(), 18, r.height());
        if (s == SC_SliderGroove) return g;
        if (s == SC_SliderHandle) {
            const int len = 26, span = (h ? g.width() : g.height()) - len - 2;
            const int pos = sliderPositionFromValue(sl->minimum, sl->maximum, sl->sliderPosition, span, sl->upsideDown);
            return h ? QRect(g.x() + 1 + pos, g.y() + 1, len, 16) : QRect(g.x() + 1, g.y() + 1 + pos, 16, len);
        }
    }
    return QProxyStyle::subControlRect(c, o, s, w);
}

QRect TenshiStyle::subElementRect(SubElement e, const QStyleOption *o, const QWidget *w) const
{
    if (e == SE_ProgressBarGroove || e == SE_ProgressBarLabel) return o->rect;
    if (e == SE_ProgressBarContents) return o->rect.adjusted(2, 2, -2, -2);
    return QProxyStyle::subElementRect(e, o, w);
}

void TenshiStyle::drawPrimitive(PrimitiveElement e, const QStyleOption *o, QPainter *p, const QWidget *w) const
{
    const QRect r = o->rect;
    const bool down = on(o, State_Sunken), checked = on(o, State_On), enabled = on(o, State_Enabled);
    const QColor ink = enabled ? Black : Dark;
    switch (e) {
    case PE_PanelButtonCommand:
    case PE_PanelButtonBevel:
        button(p, r, down || checked, face(o));
        return;
    case PE_PanelButtonTool:
        if (down || checked) pushed(p, r);
        else if (on(o, State_Raised) || on(o, State_MouseOver)) raised(p, r, face(o));
        return;
    case PE_FrameDefaultButton: case PE_FrameButtonBevel: case PE_FrameButtonTool:
        return;
    case PE_PanelLineEdit:
        if (auto f = qstyleoption_cast<const QStyleOptionFrame *>(o); f && f->lineWidth > 0)
            sunken(p, r, paper(o));
        else
            p->fillRect(r, paper(o));
        return;
    case PE_FrameLineEdit:
        edge(p, r, Dark, White);
        edge(p, r.adjusted(1, 1, -1, -1), Black, Light);
        return;
    case PE_Frame:
        if (on(o, State_Raised)) edge(p, r, White, Black);
        else {
            edge(p, r, Dark, White);
            edge(p, r.adjusted(1, 1, -1, -1), Black, Light);
        }
        return;
    case PE_PanelItemViewItem:
        // Dolphin highlights files with the program's colour for text, not the list's.
        if (w && w->parentWidget() && isDolphinPaper(w->parentWidget()) && on(o, State_Selected))
            if (auto v = qstyleoption_cast<const QStyleOptionViewItem *>(o)) {
                QStyleOptionViewItem c(*v);
                for (auto g : {QPalette::Active, QPalette::Inactive, QPalette::Disabled})
                    c.palette.setColor(g, QPalette::Highlight, QApplication::palette().color(g, QPalette::Base));
                QProxyStyle::drawPrimitive(e, &c, p, w);
                return;
            }
        break;
    case PE_FrameGroupBox: etched(p, r); return;
    case PE_FrameTabWidget:
        edge(p, r, White, Black);
        p->fillRect(r.left() + 1, r.bottom() - 1, r.width() - 2, 1, Dark);
        p->fillRect(r.right() - 1, r.top() + 1, 1, r.height() - 2, Dark);
        return;
    case PE_FrameTabBarBase:
        p->fillRect(r.left(), r.bottom(), r.width(), 1, White);
        return;
    case PE_FrameMenu: case PE_FrameWindow: edge(p, r, Black, Black); return;
    case PE_PanelMenu: fill(p, r, face(o)); return;
    case PE_PanelTipLabel: p->fillRect(r, White); edge(p, r, Black, Black); return;
    case PE_PanelStatusBar: p->fillRect(r.left(), r.top(), r.width(), 1, White); return;
    case PE_FrameStatusBarItem: return;
    case PE_FrameFocusRect:
        p->save();
        p->setPen(QPen(Dark, 1, Qt::DotLine));
        p->drawRect(r.adjusted(0, 0, -1, -1));
        p->restore();
        return;
    case PE_IndicatorItemViewItemCheck:
    case PE_IndicatorCheckBox: {
        QRect b(0, 0, 15, 15);
        b.moveCenter(r.center());
        raised(p, b, down ? Lit : face(o));
        if (on(o, State_NoChange)) p->fillRect(b.adjusted(4, 6, -5, -6), ink);
        else if (checked) glyph(p, b.x() + 3, b.y() + 2, Next::Check, ink);
        return;
    }
    case PE_IndicatorRadioButton:
        glyph(p, r.center().x() - 7, r.center().y() - 7, checked || down ? RadioOn : RadioOff, ink, enabled || !checked ? White : QColor(0xcc, 0xcc, 0xcc));
        return;
    case PE_IndicatorColumnViewArrow:
        glyph(p, r.center().x() - 3, r.center().y() - 3, Submenu, ink, on(o, State_Selected) ? Light : White);
        return;
    case PE_IndicatorArrowUp:    triangle(p, r, Qt::UpArrow, ink); return;
    case PE_IndicatorArrowDown:  triangle(p, r, Qt::DownArrow, ink); return;
    case PE_IndicatorArrowLeft:  triangle(p, r, Qt::LeftArrow, ink); return;
    case PE_IndicatorArrowRight: triangle(p, r, Qt::RightArrow, ink); return;
    case PE_IndicatorHeaderArrow:
        if (auto h = qstyleoption_cast<const QStyleOptionHeader *>(o); h && h->sortIndicator != QStyleOptionHeader::None)
            triangle(p, r, h->sortIndicator == QStyleOptionHeader::SortUp ? Qt::UpArrow : Qt::DownArrow, White, 3);
        return;
    case PE_IndicatorBranch:
        if (on(o, State_Children)) triangle(p, r, on(o, State_Open) ? Qt::DownArrow : Qt::RightArrow, Dark);
        return;
    case PE_IndicatorToolBarSeparator: {
        const bool h = on(o, State_Horizontal);
        const QPoint c = r.center();
        if (h) { p->fillRect(c.x(), r.y() + 3, 1, r.height() - 6, Dark); p->fillRect(c.x() + 1, r.y() + 3, 1, r.height() - 6, White); }
        else   { p->fillRect(r.x() + 3, c.y(), r.width() - 6, 1, Dark); p->fillRect(r.x() + 3, c.y() + 1, r.width() - 6, 1, White); }
        return;
    }
    default: break;
    }
    QProxyStyle::drawPrimitive(e, o, p, w);
}

void TenshiStyle::drawControl(ControlElement e, const QStyleOption *o, QPainter *p, const QWidget *w) const
{
    const QRect r = o->rect;
    const bool enabled = on(o, State_Enabled);
    switch (e) {
    case CE_PushButtonLabel:
        // The default button carries the return glyph on its right edge.
        if (auto b = qstyleoption_cast<const QStyleOptionButton *>(o); b && b->features & QStyleOptionButton::DefaultButton) {
            QStyleOptionButton c(*b);
            c.rect.adjust(0, 0, -14, 0);
            QProxyStyle::drawControl(e, &c, p, w);
            const int d = on(o, State_Sunken) ? 1 : 0;   // OPENSTEP does not dim the arrow of a disabled button
            glyph(p, r.right() - 19 + d, r.y() + (r.height() - Return.h) / 2 - 1 + d, Return, Black, d ? Light : White);
            return;
        }
        break;
    case CE_MenuBarEmptyArea:
        fill(p, r, face(o));
        p->fillRect(r.left(), r.bottom(), r.width(), 1, Dark);
        return;
    case CE_MenuBarItem:
        if (auto m = qstyleoption_cast<const QStyleOptionMenuItem *>(o)) {
            const bool hot = on(o, State_Selected) || on(o, State_Sunken);
            fill(p, r, face(o));
            p->fillRect(r.left(), r.bottom(), r.width(), 1, Dark);
            if (hot) raised(p, r, Lit);
            drawItemText(p, r, Qt::AlignCenter | Qt::TextShowMnemonic | Qt::TextHideMnemonic, m->palette, enabled, m->text, QPalette::ButtonText);
            return;
        }
        break;
    case CE_MenuItem:
        if (auto m = qstyleoption_cast<const QStyleOptionMenuItem *>(o)) {
            if (m->menuItemType == QStyleOptionMenuItem::Separator) {
                fill(p, r, face(o));
                p->fillRect(r.left(), r.center().y(), r.width(), 1, Dark);
                p->fillRect(r.left(), r.center().y() + 1, r.width(), 1, White);
                return;
            }
            const bool hot = on(o, State_Selected) && enabled;
            fill(p, r, hot ? Lit : face(o));
            // Every entry is its own raised cell, with a black line under it.
            edge(p, r.adjusted(0, 0, 0, -1), White, Dark);
            p->fillRect(r.left(), r.bottom(), r.width(), 1, Black);
            const QColor ink = enabled ? Black : Dark;
            int x = r.left() + 5;
            const int col = (m->menuHasCheckableItems || m->maxIconWidth) ? qMax(m->maxIconWidth, 18) : 0;
            if (col) {
                const QRect c(x, r.top(), col, r.height());
                if (m->checkType != QStyleOptionMenuItem::NotCheckable) {
                    if (m->checked) {
                        if (m->checkType == QStyleOptionMenuItem::Exclusive) {
                            p->save(); p->setRenderHint(QPainter::Antialiasing); p->setPen(Qt::NoPen); p->setBrush(ink);
                            p->drawEllipse(QPointF(c.center()), 3, 3); p->restore();
                        } else glyph(p, c.x() + (c.width() - Check.w) / 2, c.y() + (c.height() - Check.h) / 2, Next::Check, ink);
                    }
                } else if (!m->icon.isNull())
                    m->icon.paint(p, c.adjusted(1, 2, -1, -2), Qt::AlignCenter, enabled ? QIcon::Normal : QIcon::Disabled);
                x += col + 4;
            }
            const QStringList t = m->text.split(QLatin1Char('\t'));
            p->save();
            p->setFont(m->font);
            p->setPen(ink);
            const int fl = Qt::AlignVCenter | Qt::TextSingleLine | Qt::TextHideMnemonic;
            p->drawText(QRect(x, r.top(), r.right() - x - 6, r.height()), fl | Qt::AlignLeft, t[0]);
            if (t.size() > 1)
                p->drawText(r.adjusted(0, 0, -6, 0), fl | Qt::AlignRight, t[1]);
            p->restore();
            if (m->menuItemType == QStyleOptionMenuItem::SubMenu)
                glyph(p, r.right() - 12, r.y() + (r.height() - Submenu.h) / 2, Submenu, ink, hot ? Light : White);
            return;
        }
        break;
    case CE_MenuEmptyArea: fill(p, r, face(o)); return;
    case CE_HeaderSection:
        fill(p, r, on(o, State_Sunken) ? QColor(0x77, 0x77, 0x77) : Dark);
        edge(p, r, Light, Black);
        return;
    case CE_HeaderEmptyArea: fill(p, r, Dark); edge(p, r, Light, Black); return;
    case CE_HeaderLabel:
        if (auto h = qstyleoption_cast<const QStyleOptionHeader *>(o)) {
            QStyleOptionHeaderV2 c;
            if (auto h2 = qstyleoption_cast<const QStyleOptionHeaderV2 *>(o)) c = *h2;
            else static_cast<QStyleOptionHeader &>(c) = *h;
            c.palette.setColor(QPalette::ButtonText, White);
            QProxyStyle::drawControl(e, &c, p, w);
            return;
        }
        break;
    case CE_ProgressBarGroove: sunken(p, r, face(p, Light)); return;
    case CE_ProgressBarContents:
        if (auto b = qstyleoption_cast<const QStyleOptionProgressBar *>(o)) {
            const bool h = on(o, State_Horizontal);
            if (b->maximum <= b->minimum) {       // busy: diagonal hatch
                p->fillRect(r, QBrush(Dark, Qt::BDiagPattern));
                return;
            }
            const double f = double(qint64(b->progress) - b->minimum) / (qint64(b->maximum) - b->minimum);
            QRect f1 = r;
            if (h) { f1.setWidth(int(r.width() * f)); if ((o->direction == Qt::RightToLeft) != b->invertedAppearance) f1.moveRight(r.right()); }
            else   { f1.setHeight(int(r.height() * f)); if (!b->invertedAppearance) f1.moveBottom(r.bottom()); }
            fill(p, f1, Dark);
            return;
        }
        break;
    case CE_ProgressBarLabel:
        if (auto b = qstyleoption_cast<const QStyleOptionProgressBar *>(o); b && b->textVisible && on(o, State_Horizontal)) {
            const double f = b->maximum > b->minimum ? double(qint64(b->progress) - b->minimum) / (qint64(b->maximum) - b->minimum) : 0;
            const int cut = r.left() + 2 + int((r.width() - 4) * f);
            p->save();
            p->setPen(Black); p->drawText(r, Qt::AlignCenter, b->text);
            p->setClipRect(QRect(r.left(), r.top(), cut - r.left(), r.height()), Qt::IntersectClip);
            p->setPen(White); p->drawText(r, Qt::AlignCenter, b->text);
            p->restore();
            return;
        }
        break;
    case CE_TabBarTabShape:
        if (auto t = qstyleoption_cast<const QStyleOptionTab *>(o)) {
            const bool sel = on(o, State_Selected);
            const QColor f = sel ? face(o) : QColor(0x8c, 0x8c, 0x8c);
            const bool north = t->shape == QTabBar::RoundedNorth || t->shape == QTabBar::TriangularNorth;
            const bool south = t->shape == QTabBar::RoundedSouth || t->shape == QTabBar::TriangularSouth;
            if (!north && !south) { raised(p, r, f); return; }
            const QRectF q = QRectF(r).adjusted(.5, .5, -.5, north && sel ? 1.5 : -.5);
            const qreal s = 9;                     // NeXT tabs are trapezoids
            const qreal wide = north ? q.bottom() : q.top(), narrow = north ? q.top() : q.bottom();
            QPainterPath path(QPointF(q.left(), wide));
            path.lineTo(q.left() + s, narrow);
            path.lineTo(q.right() - s, narrow);
            path.lineTo(q.right(), wide);
            p->save();
            p->setRenderHint(QPainter::Antialiasing);
            p->fillPath(path, face(p, f));
            p->setPen(White);
            p->drawLine(QPointF(q.left(), wide), QPointF(q.left() + s, narrow));
            p->setPen(north ? White : Black);
            p->drawLine(QPointF(q.left() + s, narrow), QPointF(q.right() - s, narrow));
            p->setPen(Black);
            p->drawLine(QPointF(q.right() - s, narrow), QPointF(q.right(), wide));
            p->restore();
            return;
        }
        break;
    case CE_ToolBar: {
        fill(p, r, o->palette.color(QPalette::Window));
        if (on(o, State_Horizontal)) p->fillRect(r.left(), r.bottom(), r.width(), 1, Dark);
        return;
    }
    case CE_Splitter:
        fill(p, r, o->palette.color(QPalette::Window));
        if (qMin(r.width(), r.height()) >= 8) dimple(p, r);   // no room on Dolphin's thin one
        return;
    case CE_SizeGrip: return;      // the window frame has a resize bar
    case CE_ShapedFrame:
        if (auto f = qstyleoption_cast<const QStyleOptionFrame *>(o)) {
            if (f->frameShape == QFrame::HLine) {
                p->fillRect(r.left(), r.center().y(), r.width(), 1, Dark);
                p->fillRect(r.left(), r.center().y() + 1, r.width(), 1, White);
                return;
            }
            if (f->frameShape == QFrame::VLine) {
                p->fillRect(r.center().x(), r.top(), 1, r.height(), Dark);
                p->fillRect(r.center().x() + 1, r.top(), 1, r.height(), White);
                return;
            }
        }
        break;
    default: break;
    }
    QProxyStyle::drawControl(e, o, p, w);
}

void TenshiStyle::drawComplexControl(ComplexControl c, const QStyleOptionComplex *o, QPainter *p, const QWidget *w) const
{
    const QRect r = o->rect;
    const bool enabled = on(o, State_Enabled);
    const QColor ink = enabled ? Black : Dark;
    auto held = [&](SubControl s) { return on(o, State_Sunken) && (o->activeSubControls & s); };
    switch (c) {
    case CC_ScrollBar:
        if (auto sb = qstyleoption_cast<const QStyleOptionSlider *>(o)) {
            const bool h = sb->orientation == Qt::Horizontal;
            fill(p, r, Light);
            if (h) p->fillRect(r.x(), r.y(), r.width(), 1, Black);
            else p->fillRect(o->direction == Qt::RightToLeft ? r.right() : r.x(), r.y(), 1, r.height(), Black);
            // As on NeXT, a scroller with nothing to scroll shows an empty trough.
            if (sb->maximum <= sb->minimum || !enabled) {
                stipple(p, h ? r.adjusted(1, 2, -1, -1) : o->direction == Qt::RightToLeft ? r.adjusted(1, 1, -2, -1) : r.adjusted(2, 1, -1, -1));
                return;
            }
            stipple(p, proxy()->subControlRect(c, o, SC_ScrollBarGroove, w));
            const QRect a = proxy()->subControlRect(c, o, SC_ScrollBarSubLine, w), b = proxy()->subControlRect(c, o, SC_ScrollBarAddLine, w);
            if (a.isValid()) {
                button(p, a, held(SC_ScrollBarSubLine), face(o));
                glyph(p, a.x() + 3, a.y() + 3, Next::ArrowUp, Black, White, h);
                button(p, b, held(SC_ScrollBarAddLine), face(o));
                glyph(p, b.x() + 3, b.y() + 3, Next::ArrowDown, Black, White, h);
            }
            knob(p, proxy()->subControlRect(c, o, SC_ScrollBarSlider, w), face(o));
            return;
        }
        break;
    case CC_ComboBox:
        if (auto cb = qstyleoption_cast<const QStyleOptionComboBox *>(o)) {
            const QRect a = proxy()->subControlRect(c, o, SC_ComboBoxArrow, w);
            if (cb->editable) {
                sunken(p, r, paper(o));
                const QRect b = a.adjusted(1, 2, -2, -2);
                button(p, b, held(SC_ComboBoxArrow), face(o));
                triangle(p, b, Qt::DownArrow, ink);
            } else {
                button(p, r, on(o, State_Sunken), face(o));
                glyph(p, o->direction == Qt::RightToLeft ? r.left() + 6 : r.right() - 14, r.y() + (r.height() - Nub.h) / 2 - 1, Nub);
            }
            return;
        }
        break;
    case CC_SpinBox:
        if (auto sp = qstyleoption_cast<const QStyleOptionSpinBox *>(o)) {
            sunken(p, r, paper(o));
            if (sp->buttonSymbols != QAbstractSpinBox::NoButtons)
                for (auto s : {SC_SpinBoxUp, SC_SpinBoxDown}) {
                    const QRect b = proxy()->subControlRect(c, o, s, w);
                    const bool can = sp->stepEnabled & (s == SC_SpinBoxUp ? QAbstractSpinBox::StepUpEnabled : QAbstractSpinBox::StepDownEnabled);
                    button(p, b, held(s), face(o));
                    triangle(p, b, s == SC_SpinBoxUp ? Qt::UpArrow : Qt::DownArrow, can && enabled ? Black : Dark, 3);
                }
            return;
        }
        break;
    case CC_Slider:
        if (auto sl = qstyleoption_cast<const QStyleOptionSlider *>(o)) {
            const bool h = sl->orientation == Qt::Horizontal;
            const QRect g = proxy()->subControlRect(c, o, SC_SliderGroove, w), k = proxy()->subControlRect(c, o, SC_SliderHandle, w);
            fill(p, g, QColor(0x80, 0x80, 0x80));
            edge(p, g, Black, White);
            raised(p, k, face(o));
            if (h) { p->fillRect(k.center().x(), k.y() + 2, 1, k.height() - 4, Dark); p->fillRect(k.center().x() + 1, k.y() + 2, 1, k.height() - 4, White); }
            else   { p->fillRect(k.x() + 2, k.center().y(), k.width() - 4, 1, Dark); p->fillRect(k.x() + 2, k.center().y() + 1, k.width() - 4, 1, White); }
            return;
        }
        break;
    case CC_GroupBox:
        if (auto g = qstyleoption_cast<const QStyleOptionGroupBox *>(o)) {
            if (o->subControls & SC_GroupBoxFrame) {
                const QRect f = proxy()->subControlRect(c, o, SC_GroupBoxFrame, w);
                QRect gap;
                if (!g->text.isEmpty()) gap |= proxy()->subControlRect(c, o, SC_GroupBoxLabel, w);
                if (o->subControls & SC_GroupBoxCheckBox) gap |= proxy()->subControlRect(c, o, SC_GroupBoxCheckBox, w);
                p->save();
                if (!gap.isEmpty()) p->setClipRegion(QRegion(r) - gap.adjusted(-4, 0, 4, 0), Qt::IntersectClip);
                if (g->features & QStyleOptionFrame::Flat) {
                    p->fillRect(f.left(), f.top(), f.width(), 1, Dark);
                    p->fillRect(f.left(), f.top() + 1, f.width(), 1, White);
                } else etched(p, f);
                p->restore();
            }
            if (!g->text.isEmpty())
                drawItemText(p, proxy()->subControlRect(c, o, SC_GroupBoxLabel, w),
                             Qt::AlignCenter | Qt::TextHideMnemonic, g->palette, enabled, g->text, QPalette::WindowText);
            if (o->subControls & SC_GroupBoxCheckBox) {
                QStyleOptionButton b;
                b.QStyleOption::operator=(*o);
                b.rect = proxy()->subControlRect(c, o, SC_GroupBoxCheckBox, w);
                proxy()->drawPrimitive(PE_IndicatorCheckBox, &b, p, w);
            }
            return;
        }
        break;
    default: break;
    }
    QProxyStyle::drawComplexControl(c, o, p, w);
}
