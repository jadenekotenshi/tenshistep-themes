// tenshistep-dock: a column of 64 px tiles that holds Window Maker dockapps.
//
//   tenshistep-dock place X Y W H TOP WIDTH [METAL]  be the dock, or move the one that is running: the
//                                             screen's rectangle, then the dock's top edge on it and
//                                             its width, and 1 for brushed steel
//   tenshistep-dock add                       ask for a dockapp to run
//
// Dockapps are X11 programs, so this is one too, on Wayland through XWayland. A dockapp says it is one by
// asking to start "withdrawn" and usually names a small icon window to show instead of its own; a window
// manager with a dock moves that window into a tile. KWin has none and shows an ordinary window, so this
// takes them over, whoever started them. What is in the dock is kept in ~/.config/tenshistep-dock, one
// command per line, and started again next time.
#include <QtDBus>
#include <QtWidgets>
#include <csignal>
#include <memory>
#include <sys/prctl.h>
#include <sys/signalfd.h>
#include <unistd.h>
#include <xcb/xcb.h>
#include "steel.h"

template<typename T> using Reply = std::unique_ptr<T, decltype(&free)>;
#define ASK(call, ...) Reply<call##_reply_t>(call##_reply(X, call(X, __VA_ARGS__), nullptr), &free)
static xcb_connection_t *X;          // our own connection, apart from Qt's
static xcb_window_t root;
static xcb_atom_t atom(const char *name)
{
    static QHash<QByteArray, xcb_atom_t> known;
    xcb_atom_t &a = known[name];
    if (!a) if (auto r = ASK(xcb_intern_atom, 0, uint16_t(strlen(name)), name)) a = r->atom;
    return a;
}
static QByteArray propertyOf(xcb_window_t w, xcb_atom_t name)
{
    auto r = ASK(xcb_get_property, 0, w, name, XCB_ATOM_ANY, 0, 4096);
    return r ? QByteArray(static_cast<const char *>(xcb_get_property_value(r.get())), xcb_get_property_value_length(r.get())) : QByteArray();
}
static xcb_window_t parentOf(xcb_window_t w) { auto r = ASK(xcb_query_tree, w); return r ? r->parent : 0; }

struct Hints { bool dockapp = false; xcb_window_t icon = 0; };
static Hints hintsOf(xcb_window_t w)
{
    Hints h;
    const QByteArray raw = propertyOf(w, XCB_ATOM_WM_HINTS);
    if (raw.size() < 5 * 4) return h;
    const auto *v = reinterpret_cast<const uint32_t *>(raw.constData());   // flags, input, state, icon pixmap, icon window
    h.dockapp = (v[0] & 2) && v[2] == 0;                                   // initial state given, and it is Withdrawn
    if (v[0] & 8) h.icon = v[4];
    return h;
}

static QString joined(const QStringList &args)   // what QProcess::splitCommand undoes
{
    QStringList out;
    for (QString a : args) {
        a.replace('"', "\"\"\"");
        out << (a.isEmpty() || a.contains(QRegularExpression("\\s")) ? '"' + a + '"' : a);
    }
    return out.join(' ');
}

struct Entry {
    QString command;                 // empty: a program that does not say how it was started, so it is not kept
    QPointer<QProcess> process;      // if we started it
    xcb_window_t main = 0, shown = 0;
    QSize size;
};

class Dock : public QWidget
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.tenshistep.Dock")
public:
    Dock() : QWidget(nullptr, Qt::FramelessWindowHint | Qt::WindowDoesNotAcceptFocus)
    {
        setAttribute(Qt::WA_X11NetWmWindowTypeDock);
        setAttribute(Qt::WA_ShowWithoutActivating);
        setAttribute(Qt::WA_AlwaysShowToolTips);
        setWindowTitle(tr("Dockapps"));
        winId();
        syncQt();
        // A place for the windows dockapps do not show, out of the window manager's sight.
        pit = xcb_generate_id(X);
        const uint32_t yes = 1;
        xcb_create_window(X, 0, pit, root, -10, -10, 1, 1, 0, XCB_WINDOW_CLASS_INPUT_OUTPUT, XCB_COPY_FROM_PARENT, XCB_CW_OVERRIDE_REDIRECT, &yes);
        const uint32_t watch = XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY | XCB_EVENT_MASK_PROPERTY_CHANGE;
        xcb_change_window_attributes(X, root, XCB_CW_EVENT_MASK, &watch);
        // Control and right click opens our menu even where a dockapp takes the clicks itself.
        for (int lock : {0, int(XCB_MOD_MASK_LOCK), int(XCB_MOD_MASK_2), int(XCB_MOD_MASK_LOCK | XCB_MOD_MASK_2)})
            xcb_grab_button(X, 0, winId(), XCB_EVENT_MASK_BUTTON_PRESS, XCB_GRAB_MODE_ASYNC, XCB_GRAB_MODE_ASYNC, 0, 0, 3, XCB_MOD_MASK_CONTROL | lock);
        auto *n = new QSocketNotifier(xcb_get_file_descriptor(X), QSocketNotifier::Read, this);
        connect(n, &QSocketNotifier::activated, this, &Dock::events);
        // Replies read events off the socket too, so look at the queue once more before every sleep.
        connect(QCoreApplication::eventDispatcher(), &QAbstractEventDispatcher::aboutToBlock, this, &Dock::events);
        connect(qApp, &QGuiApplication::screenAdded, this, &Dock::watchScreen);
        connect(qApp, &QGuiApplication::screenRemoved, this, [this] { arrange(); });
        for (QScreen *s : qApp->screens()) watchScreen(s);

        QFile f(file());
        if (f.open(QFile::ReadOnly))
            for (const QString &line : QString::fromUtf8(f.readAll()).split('\n'))
                if (!line.trimmed().isEmpty()) entries.append({line.trimmed(), {}, 0, 0, {}});
        // Those that run already, then the rest of the list.
        QList<xcb_window_t> there;
        if (auto t = ASK(xcb_query_tree, root)) there.append(QList<xcb_window_t>(xcb_query_tree_children(t.get()), xcb_query_tree_children(t.get()) + xcb_query_tree_children_length(t.get())));
        const QByteArray managed = propertyOf(root, atom("_NET_CLIENT_LIST"));
        for (int i = 0; i + 4 <= managed.size(); i += 4) there.append(*reinterpret_cast<const uint32_t *>(managed.constData() + i));
        for (xcb_window_t w : there) consider(w);
        QTimer::singleShot(700, this, [this] { for (int i = 0; i < entries.size(); i++) if (!entries[i].main) start(i); });
    }
    void leave()      // give back what others started; what we started ends with us
    {
        for (Entry &e : entries) {
            if (e.process) { e.process->disconnect(this); e.process->terminate(); }
            else for (xcb_window_t w : {e.shown, e.main}) if (w) { xcb_unmap_window(X, w); xcb_reparent_window(X, w, root, -200, -200); }
        }
        xcb_flush(X);
        qApp->quit();
    }

public Q_SLOTS:
    Q_SCRIPTABLE void place(int sx, int sy, int sw, int sh, int top, int width, int steel)
    {
        if (metal != bool(steel)) { metal = steel; update(); }
        wanted = QRect(sx, sy, sw, sh); wantedTop = top; wantedWidth = width;
        arrange();
    }
    Q_SCRIPTABLE void add()
    {
        QStringList there;
        for (const char *n : {"aclock.app", "asmon", "wmacpi", "wmauda", "wmbutton", "wmcliphist", "wmcore", "wmcpuload", "wmcube", "wmdate", "wmdiskmon", "wmforecast", "wmfrog", "wmfsm", "wmgtemp",
                              "wmhdplop", "wmifinfo", "wmifs", "wmitime", "wmmemload", "wmmisc", "wmmixer", "wmmon", "wmmoonclock", "wmnd", "wmppp", "wmressel", "wmshutdown", "wmstickynotes", "wmsun",
                              "wmsysmon", "wmtime", "wmtop", "wmusic", "wmweather", "wmxres"})
            if (!QStandardPaths::findExecutable(n).isEmpty() && !has(n)) there << n;
        auto *ask = new QInputDialog;
        ask->setAttribute(Qt::WA_DeleteOnClose);
        ask->setWindowTitle(tr("Add Dockapp"));
        ask->setLabelText(there.isEmpty() ? tr("Command to run. No others were found; Debian has many, such as wmcore and wmmoonclock.") : tr("Dockapp to run:"));
        ask->setComboBoxItems(there); ask->setComboBoxEditable(true);
        connect(ask, &QInputDialog::textValueSelected, this, [this](const QString &t) {
            if (t.trimmed().isEmpty()) return;
            entries.append({t.trimmed(), {}, 0, 0, {}}); save();
            start(entries.size() - 1, true);
        });
        ask->show(); ask->activateWindow();
    }

protected:
    void paintEvent(QPaintEvent *) override
    {
        QPainter p(this);
        const QRect all = rect();
        p.fillRect(all, metal ? steel(QColor(0xb0, 0xb3, 0xb8)) : QBrush(QColor(0xaa, 0xaa, 0xaa)));
        auto edge = [&](int l, int t, int w, int h, QRgb c) { p.fillRect(l, t, w, h, QColor(c)); };
        const int w = width(), h = height();
        edge(0, 0, w, 1, 0xffffff); edge(0, 0, 1, h, 0xffffff);
        edge(1, h - 2, w - 2, 1, 0x555555); edge(w - 2, 1, 1, h - 2, 0x555555);
        edge(0, h - 1, w, 1, 0x000000); edge(w - 1, 0, 1, h, 0x000000);
        const int n = shownCount();
        for (int i = 0; i < n; i++) {
            const QRect r = tile(i);
            // The Dock tile of the front panel (Plate.qml), measured from OPENSTEP 4.2.
            const int s = r.width();
            p.fillRect(r, Qt::white);
            QLinearGradient g(r.topLeft() + QPoint(2, 2), r.topLeft() + QPoint(s - 2, s - 2));
            g.setColorAt(0, QColor(0xaa, 0xaa, 0xb7)); g.setColorAt(1, QColor(0x55, 0x55, 0x65));
            if (metal) p.drawImage(r.adjusted(2, 2, -2, -2), QImage(QStringLiteral(":/tenshistep/tile.png")));
            else p.fillRect(r.adjusted(2, 2, -2, -2), g);
            edge(r.x() + 2, r.y() + s - 2, s - 3, 1, 0x26262a); edge(r.x() + s - 2, r.y() + 2, 1, s - 3, 0x26262a);
            edge(r.x() + 1, r.y() + s - 1, s - 1, 1, 0x000000); edge(r.x() + s - 1, r.y(), 1, s, 0x000000);
        }
    }
    void contextMenuEvent(QContextMenuEvent *e) override { menuAt(e->pos()); }
    bool event(QEvent *e) override
    {
        if (e->type() == QEvent::ToolTip) {
            auto *h = static_cast<QHelpEvent *>(e);
            const int i = entryAt(h->pos());
            if (i >= 0) QToolTip::showText(h->globalPos(), nameOf(entries[i])); else QToolTip::hideText();
            return true;
        }
        return QWidget::event(e);
    }

private:
    bool metal = false;
    QPoint home;                     // where the dock belongs
    QList<Entry> entries;            // in the order of the tiles; those without a window have none
    QHash<xcb_window_t, int> tries;         // waiting for KWin to let go
    QHash<xcb_window_t, qint64> waits;      // since when, for KWin to take hold
    xcb_window_t pit = 0;
    QRect wanted; int wantedTop = -1, wantedWidth = 72;
    double scale = 1; int across = 1, down = 1;

    static QString file() { return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + "/tenshistep-dock"; }
    void save()
    {
        QSaveFile f(file());
        if (!f.open(QFile::WriteOnly)) return;
        for (const Entry &e : entries) if (!e.command.isEmpty()) f.write(e.command.toUtf8() + '\n');
        f.commit();
    }
    static QString program(const QString &command) { return QFileInfo(QProcess::splitCommand(command).value(0)).fileName(); }
    bool has(const QString &name) const { for (const Entry &e : entries) if (program(e.command) == name) return true; return false; }
    QString nameOf(const Entry &e) const { return e.command.isEmpty() ? tr("Dockapp") : program(e.command); }
    static void syncQt() { if (auto *n = qApp->nativeInterface<QNativeInterface::QX11Application>()) free(xcb_get_input_focus_reply(n->connection(), xcb_get_input_focus(n->connection()), nullptr)); }

    // ---- starting and taking over
    void start(int i, bool tell = false)
    {
        QStringList args = QProcess::splitCommand(entries[i].command);
        if (args.isEmpty()) return;
        auto *p = new QProcess(this);
        p->setProgram(args.takeFirst()); p->setArguments(args);
        p->setStandardOutputFile(QProcess::nullDevice()); p->setStandardErrorFile(QProcess::nullDevice());
        p->setChildProcessModifier([] { sigset_t none; sigemptyset(&none); sigprocmask(SIG_SETMASK, &none, nullptr); prctl(PR_SET_PDEATHSIG, SIGTERM); });
        connect(p, &QProcess::finished, p, &QObject::deleteLater);
        connect(p, &QProcess::errorOccurred, this, [this, p, tell, name = p->program()](QProcess::ProcessError why) {
            if (why != QProcess::FailedToStart) return;
            p->deleteLater();
            if (!tell) return;       // at login a program that has been uninstalled just has no tile
            for (int i = 0; i < entries.size(); i++) if (entries[i].process == p) { entries.removeAt(i); save(); break; }
            auto *box = new QMessageBox(QMessageBox::Warning, tr("Add Dockapp"), tr("“%1” could not be started.").arg(name), QMessageBox::Ok);
            box->setAttribute(Qt::WA_DeleteOnClose); box->show();
        });
        entries[i].process = p;
        p->start();
    }
    // Ask the window manager to let go of a window, the way ICCCM says; it puts it back at the root.
    void withdraw(xcb_window_t w)
    {
        xcb_unmap_window(X, w);
        xcb_unmap_notify_event_t u{}; u.response_type = XCB_UNMAP_NOTIFY; u.event = root; u.window = w;
        xcb_send_event(X, 0, root, XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT | XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY, reinterpret_cast<const char *>(&u));
        xcb_flush(X);
    }
    // KWin may have been framing a window at the moment it was taken, and then has it after all. Take it back.
    void reclaim(xcb_window_t w, int left = 40)
    {
        for (const Entry &e : entries) {
            if (w != e.main && w != e.shown) continue;
            const xcb_window_t home = w == e.shown ? xcb_window_t(winId()) : pit, now = parentOf(w);
            if (!now || now == home) return;
            if (now != root && left > 0) {
                if (left == 40) withdraw(w);
                QTimer::singleShot(50, this, [this, w, left] { reclaim(w, left - 1); });
                return;
            }
            xcb_reparent_window(X, w, home, 0, 0);
            if (w == e.shown) { xcb_map_window(X, w); arrange(); }
            xcb_flush(X);
            return;
        }
    }
    void consider(xcb_window_t w)
    {
        if (w == pit || w == winId()) return;
        for (const Entry &e : entries) if (w == e.main || w == e.shown) return;
        const Hints h = hintsOf(w);
        if (!h.dockapp) return;
        auto a = ASK(xcb_get_window_attributes, w);
        if (!a || a->override_redirect) return;
        if (parentOf(w) != root && tries[w] < 20) {        // the window manager has it
            if (!tries[w]++) withdraw(w);
            QTimer::singleShot(50, this, [this, w] { consider(w); });
            return;
        }
        // Still at the root: KWin may be about to frame it, and taking it in the middle of that confuses both.
        // Give KWin half a second first, unless it has just handed the window back.
        const qint64 now = QDeadlineTimer::current().deadline();
        if (!waits.contains(w)) waits[w] = now;
        if (!tries.contains(w) && now - waits[w] < 500) { QTimer::singleShot(50, this, [this, w] { consider(w); }); return; }
        tries.remove(w); waits.remove(w);
        take(w, h.icon ? h.icon : w);
    }
    void take(xcb_window_t main, xcb_window_t shown)
    {
        auto g = ASK(xcb_get_geometry, shown);
        if (!g && shown != main) { shown = main; g = ASK(xcb_get_geometry, shown); }
        if (!g) return;
        QStringList args;
        for (const QByteArray &a : propertyOf(main, XCB_ATOM_WM_COMMAND).split('\0')) args << QString::fromLocal8Bit(a);
        if (!args.isEmpty()) args.removeLast();      // it ends with a zero
        const QString command = joined(args), cls = QString::fromLocal8Bit(propertyOf(main, XCB_ATOM_WM_CLASS).split('\0').value(0));
        int at = -1;
        auto find = [&](auto same) { for (int i = 0; at < 0 && i < entries.size(); i++) if (!entries[i].main && same(entries[i])) at = i; };
        find([&](const Entry &e) { return e.process && !command.isEmpty() && e.command == command; });
        find([&](const Entry &e) { return e.process && (program(e.command) == program(command) || program(e.command) == cls); });
        find([&](const Entry &e) { return !e.process && !command.isEmpty() && e.command == command; });
        if (at < 0) {
            if (command.isEmpty()) {     // perhaps one of ours that has just started and does not say its name
                find([&](const Entry &e) { return e.process && e.process->state() != QProcess::NotRunning; });
            }
            if (at < 0) { entries.append({command, {}, 0, 0, {}}); at = entries.size() - 1; save(); }
        }
        Entry &e = entries[at];
        e.main = main; e.shown = shown; e.size = QSize(g->width, g->height);
        for (xcb_window_t w : {main, shown}) {
            const uint32_t watch = XCB_EVENT_MASK_STRUCTURE_NOTIFY;
            xcb_change_window_attributes(X, w, XCB_CW_EVENT_MASK, &watch);
            xcb_change_save_set(X, XCB_SET_MODE_INSERT, w);
        }
        if (main != shown) xcb_reparent_window(X, main, pit, 0, 0);
        const uint32_t none = 0;
        xcb_configure_window(X, shown, XCB_CONFIG_WINDOW_BORDER_WIDTH, &none);
        xcb_reparent_window(X, shown, winId(), 0, 0);
        xcb_map_window(X, shown);
        arrange();
    }
    void gone(xcb_window_t w)
    {
        for (Entry &e : entries) {
            if (w != e.main && w != e.shown) continue;
            e.main = e.shown = 0;
            if (e.command.isEmpty()) entries.removeIf([](const Entry &o) { return o.command.isEmpty() && !o.main; });
            arrange();
            return;
        }
    }
    void events()
    {
        while (auto *raw = xcb_poll_for_event(X)) {
            Reply<xcb_generic_event_t> keep(raw, &free);
            switch (raw->response_type & 0x7f) {
            case XCB_CREATE_NOTIFY: {
                auto *e = reinterpret_cast<xcb_create_notify_event_t *>(raw);
                if (e->parent != root || e->override_redirect) break;
                const uint32_t watch = XCB_EVENT_MASK_PROPERTY_CHANGE;
                xcb_change_window_attributes(X, e->window, XCB_CW_EVENT_MASK, &watch);
                consider(e->window);
                break;
            }
            case XCB_PROPERTY_NOTIFY: {
                auto *e = reinterpret_cast<xcb_property_notify_event_t *>(raw);
                if (e->window == root) { if (e->atom == atom("_NET_ACTIVE_WINDOW")) activeChanged(); break; }
                // Give it a moment: the hints often come before the rest of what we want to know.
                if (e->atom == XCB_ATOM_WM_HINTS) QTimer::singleShot(30, this, [this, w = e->window] { consider(w); });
                break;
            }
            case XCB_MAP_NOTIFY: {
                auto *e = reinterpret_cast<xcb_map_notify_event_t *>(raw);
                if (e->event == root) consider(e->window);
                break;
            }
            case XCB_CONFIGURE_NOTIFY: {     // some settle on their size late
                auto *e = reinterpret_cast<xcb_configure_notify_event_t *>(raw);
                for (Entry &o : entries) if (o.shown == e->window && o.size != QSize(e->width, e->height)) { o.size = QSize(e->width, e->height); arrange(); break; }
                break;
            }
            case XCB_REPARENT_NOTIFY: {
                auto *e = reinterpret_cast<xcb_reparent_notify_event_t *>(raw);
                if (e->event != e->window || e->parent == pit || e->parent == winId()) break;
                QTimer::singleShot(50, this, [this, w = e->window] { reclaim(w); });     // once KWin is done
                break;
            }
            case XCB_DESTROY_NOTIFY: tries.remove(reinterpret_cast<xcb_destroy_notify_event_t *>(raw)->window); waits.remove(reinterpret_cast<xcb_destroy_notify_event_t *>(raw)->window); gone(reinterpret_cast<xcb_destroy_notify_event_t *>(raw)->window); break;
            case XCB_BUTTON_PRESS: {
                auto *e = reinterpret_cast<xcb_button_press_event_t *>(raw);
                xcb_ungrab_pointer(X, e->time); xcb_flush(X);
                const QPoint at(e->event_x, e->event_y);
                QTimer::singleShot(0, this, [this, at] { menuAt(at); });
                break;
            }
            }
        }
        xcb_flush(X);
    }

    // ---- looks
    static void offTaskbar(QWidget *w)      // KWin sees to this for docks on X11, but not on Wayland
    {
        xcb_client_message_event_t m{};
        m.response_type = XCB_CLIENT_MESSAGE; m.format = 32; m.window = w->winId(); m.type = atom("_NET_WM_STATE");
        syncQt();
        for (auto two : {std::pair("_NET_WM_STATE_SKIP_TASKBAR", "_NET_WM_STATE_SKIP_PAGER"), std::pair("_KDE_NET_WM_STATE_SKIP_SWITCHER", "_NET_WM_STATE_SKIP_TASKBAR")}) {
            m.data.data32[0] = 1; m.data.data32[1] = atom(two.first); m.data.data32[2] = atom(two.second); m.data.data32[3] = 1;
            xcb_send_event(X, 0, root, XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT | XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY, reinterpret_cast<const char *>(&m));
        }
        xcb_flush(X);
    }
    int shownCount() const { return std::count_if(entries.begin(), entries.end(), [](const Entry &e) { return e.shown; }); }
    int side() const { return qRound(64 * scale); }
    int rim() const { return (qRound(wantedWidth * scale) - side()) / 2; }
    QRect tile(int i) const { const int s = side(); return QRect(rim() + (across - 1 - i / down) * s, rim() + (i % down) * s, s, s); }
    int entryAt(const QPoint &p) const
    {
        int t = 0;
        for (int i = 0; i < entries.size(); i++) if (entries[i].shown && tile(t++).contains(p)) return i;
        return -1;
    }
    void watchScreen(QScreen *s) { connect(s, &QScreen::geometryChanged, this, [this] { arrange(); }); arrange(); }
    // KWin sometimes puts the dock in the corner when it appears while the theme changes, and Qt does not
    // hear of it. So ask X11 where it is, and send it back.
    void settle()
    {
        if (!isVisible()) return;
        auto at = ASK(xcb_translate_coordinates, winId(), root, 0, 0);
        if (!at || QPoint(at->dst_x, at->dst_y) == home) return;
        const uint32_t to[] = {uint32_t(home.x()), uint32_t(home.y())};
        xcb_configure_window(X, winId(), XCB_CONFIG_WINDOW_X | XCB_CONFIG_WINDOW_Y, to);
        xcb_flush(X);
    }
    void arrange()
    {
        // Our own pixels are X11's; the desktop's may be larger. Find the screen that has the same shape and place.
        QRect screen = QGuiApplication::primaryScreen() ? QGuiApplication::primaryScreen()->geometry() : QRect(0, 0, 1, 1);
        scale = 1;
        if (wanted.isValid()) for (QScreen *s : qApp->screens()) {
            const QRect g = s->geometry(); const double k = double(g.width()) / wanted.width();
            if (qAbs(g.height() - k * wanted.height()) <= 2 && qAbs(g.x() - k * wanted.x()) <= 2 && qAbs(g.y() - k * wanted.y()) <= 2) { screen = g; scale = k; break; }
        }
        const int n = shownCount();
        const int top = wantedTop < 0 ? 0 : qRound(wantedTop * scale);
        down = qMax(1, (screen.height() - top - 2 * rim()) / side());
        across = qMax(1, (n + down - 1) / down);
        const QSize size(across * side() + 2 * rim(), qMin(qMax(n, 1), down) * side() + 2 * rim());
        const QRect place(QPoint(screen.x() + screen.width() - size.width(), screen.y() + top), size);
        setFixedSize(size); home = place.topLeft(); move(home);
        int t = 0;
        for (const Entry &e : entries) {
            if (!e.shown) continue;
            const QRect r = tile(t++);
            const uint32_t at[] = {uint32_t(r.x() + (r.width() - e.size.width()) / 2), uint32_t(r.y() + (r.height() - e.size.height()) / 2)};
            xcb_configure_window(X, e.shown, XCB_CONFIG_WINDOW_X | XCB_CONFIG_WINDOW_Y, at);
        }
        // Keep maximized windows clear. Distances count from the edge of all screens together.
        auto all = ASK(xcb_get_geometry, root);
        const bool outer = all && screen.x() + screen.width() == all->width;
        const uint32_t strut[12] = {0, outer && n ? uint32_t(size.width()) : 0, 0, 0, 0, 0, uint32_t(place.top()), uint32_t(place.bottom()), 0, 0, 0, 0};
        xcb_change_property(X, XCB_PROP_MODE_REPLACE, winId(), atom("_NET_WM_STRUT_PARTIAL"), XCB_ATOM_CARDINAL, 32, 12, strut);
        xcb_flush(X);
        if (n > 0 && !isVisible()) { show(); offTaskbar(this); } else if (n == 0) hide();
        for (int ms : {400, 1200, 3000}) QTimer::singleShot(ms, this, &Dock::settle);
        update();
    }
    // On Wayland X11 programs do not hear of clicks on other windows, so an open menu would stay. Hold the
    // focus with a window of one pixel meanwhile; when something else gets it, the menu goes.
    QPointer<QMenu> menu; QPointer<QWidget> holder; bool held = false;
    void activeChanged()
    {
        if (!menu || !holder) return;
        const QByteArray now = propertyOf(root, atom("_NET_ACTIVE_WINDOW"));
        const bool ours = now.size() >= 4 && *reinterpret_cast<const uint32_t *>(now.constData()) == holder->winId();
        if (ours) held = true; else if (held) menu->close();
    }
    void menuAt(const QPoint &p)
    {
        if (menu) return;
        const int i = entryAt(p);
        QMenu m;
        QAction *up = nullptr, *dn = nullptr, *off = nullptr;
        if (i >= 0) {
            m.setTitle(nameOf(entries[i]));
            up = m.addAction(tr("Move Up")); dn = m.addAction(tr("Move Down")); off = m.addAction(tr("Remove %1").arg(nameOf(entries[i])));
            m.addSeparator();
        }
        const xcb_window_t which = i >= 0 ? entries[i].main : 0;
        QAction *more = m.addAction(tr("Add Dockapp…"));
        QWidget hold(nullptr, Qt::Tool | Qt::FramelessWindowHint);
        if (qEnvironmentVariableIsSet("WAYLAND_DISPLAY")) {
            hold.setGeometry(QRect(mapToGlobal(QPoint(1, 1)), QSize(1, 1)));
            holder = &hold; held = false;
            hold.show(); offTaskbar(&hold); hold.activateWindow();
        }
        menu = &m;
        QAction *did = m.exec(mapToGlobal(p));
        hold.hide();
        if (!did) return;
        if (did == more) { add(); return; }
        int now = -1;                // it may have moved or ended while the menu was open
        for (int k = 0; k < entries.size(); k++) if (entries[k].main == which) now = k;
        if (now < 0) return;
        if (did == off) {
            const Entry e = entries.takeAt(now);
            if (e.process) e.process->terminate();
            xcb_kill_client(X, e.main);
        } else {
            const int step = did == up ? -1 : 1;
            for (int k = now + step; k >= 0 && k < entries.size(); k += step) if (entries[k].shown) { entries.move(now, k); break; }
        }
        save(); arrange();
    }
};

int main(int argc, char **argv)
{
    const QStringList args(argv + 1, argv + argc);
    const char *service = "org.tenshistep.Dock";
    if (!args.isEmpty() && !(args[0] == "add" && args.size() == 1) && !(args[0] == "place" && (args.size() == 7 || args.size() == 8))) {
        fprintf(stderr, "usage: tenshistep-dock [add | place X Y W H TOP WIDTH [METAL]]\n");
        return 2;
    }
    sigset_t stop; sigemptyset(&stop); sigaddset(&stop, SIGTERM); sigaddset(&stop, SIGINT); sigaddset(&stop, SIGHUP);
    sigprocmask(SIG_BLOCK, &stop, nullptr);          // before Qt starts any thread
    qputenv("QT_QPA_PLATFORM", "xcb");
    qputenv("QT_ENABLE_HIGHDPI_SCALING", "0");       // tiles are placed in X11's own pixels
    QApplication app(argc, argv);
    qunsetenv("QT_QPA_PLATFORM"); qunsetenv("QT_ENABLE_HIGHDPI_SCALING");      // not for what we start
    app.setApplicationName("tenshistep-dock"); app.setQuitOnLastWindowClosed(false);
    QDBusConnection bus = QDBusConnection::sessionBus();
    QList<QVariant> numbers;
    for (const QString &a : args.mid(1)) numbers << a.toInt();
    if (args.size() == 7) numbers << 0;
    if (!bus.registerService(service)) {
        if (args.isEmpty()) return 0;
        QDBusMessage m = QDBusMessage::createMethodCall(service, "/Dock", service, args[0]);
        m.setArguments(numbers);
        return bus.call(m).type() == QDBusMessage::ErrorMessage;
    }
    int screen; X = xcb_connect(nullptr, &screen);
    if (xcb_connection_has_error(X)) return 1;
    auto it = xcb_setup_roots_iterator(xcb_get_setup(X));
    while (screen-- > 0) xcb_screen_next(&it);
    root = it.data->root;
    Dock dock;
    bus.registerObject("/Dock", &dock, QDBusConnection::ExportScriptableSlots);
    if (args.value(0) == "place") dock.place(numbers[0].toInt(), numbers[1].toInt(), numbers[2].toInt(), numbers[3].toInt(), numbers[4].toInt(), numbers[5].toInt(), numbers[6].toInt());
    if (args.value(0) == "add") dock.add();
    QSocketNotifier ends(signalfd(-1, &stop, SFD_CLOEXEC), QSocketNotifier::Read);
    QObject::connect(&ends, &QSocketNotifier::activated, &dock, &Dock::leave);
    return app.exec();
}
#include "dock.moc"
