import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.private.sessions as Sessions
import org.kde.taskmanager as TaskManager
import org.kde.kwindowsystem

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    // "title|launcher|a;b;c"
    function parse(s) {
        const f = s.split("|");
        return { title: f[0] || "", launcher: f[1] || "", extra: (f[2] || "").split(";").filter(x => x.length > 0) };
    }
    readonly property var leftSlots: Plasmoid.configuration.leftTiles.map(parse)
    readonly property var rightSlots: Plasmoid.configuration.rightTiles.map(parse)

    // Tiles can be added, by dropping a taskbar button here, and taken off from the right-click menu.
    property var aimed: null       // the app tile last right-clicked
    function save(left, right) {
        const line = t => [t.title, t.launcher, t.extra.join(";")].join("|");
        Plasmoid.configuration.leftTiles = left.map(line);
        Plasmoid.configuration.rightTiles = right.map(line);
    }
    function launcherOf(s) {       // Plasma's task manager hands out the path of the .desktop file
        const m = String(s).trim().match(/^file:.*\/applications\/(.*\.desktop)$/);
        const u = m ? "applications:" + m[1].replace(/\//g, "-") : String(s).trim();
        return /[|;,]/.test(u) ? "" : u;
    }
    function place(url, onLeft, index) {   // a program that has a tile already is moved, drawer and all
        const sides = [leftSlots.slice(), rightSlots.slice()], to = onLeft ? 0 : 1;
        let tile = { title: "", launcher: url, extra: [] };
        for (let s = 0; s < 2; s++) {
            const at = sides[s].findIndex(t => t.launcher === url);
            if (at < 0) continue;
            tile = sides[s].splice(at, 1)[0];
            if (s === to && at < index) index--;
        }
        sides[to].splice(index, 0, tile);
        save(sides[0], sides[1]);
    }
    function takeOff(url) { aimed = null; save(leftSlots.filter(t => t.launcher !== url), rightSlots.filter(t => t.launcher !== url)) }
    function changeDrawer(owner, change) {     // change: list of drawer programs -> new list
        const each = t => t.launcher === owner ? { title: t.title, launcher: t.launcher, extra: change(t.extra) } : t;
        drawer.visible = false;                // its tile is about to be made anew
        save(leftSlots.map(each), rightSlots.map(each));
    }
    function putAway(owner, url) { if (url !== owner) changeDrawer(owner, l => l.includes(url) ? l : l.concat([url])) }
    function takeOut(owner, url) { changeDrawer(owner, l => l.filter(u => u !== url)) }
    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: root.aimed ? i18n("Remove %1 from Front Panel", root.aimed.title) : ""
            icon.name: "list-remove"
            visible: root.aimed !== null
            onTriggered: root.takeOff(root.aimed.launcher)
        }
    ]

    property var apps: ({})        // launcher url -> installed application
    property var windows: []       // open windows
    property var drawerOwner: null
    property string drawerTarget: ""   // launcher of the tile whose drawer a dragged button would go into

    TaskManager.TasksModel {
        id: launchers
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortManual
        hideActivatedLaunchers: false
        launcherList: root.leftSlots.concat(root.rightSlots).reduce((a, t) => a.concat([t.launcher], t.extra), [])
    }
    Instantiator {
        model: launchers
        delegate: QtObject {
            required property int index
            required property var model
            readonly property bool launcher: model.IsLauncher === true
            readonly property string url: String(model.LauncherUrlWithoutIcon || "")
            readonly property string name: model.AppName || ""
            readonly property var icon: model.decoration
            readonly property string caption: model.display || ""
            readonly property bool minimized: model.IsMinimized === true
            readonly property bool active: model.IsActive === true
            readonly property bool skip: model.SkipTaskbar === true
            onNameChanged: refresh.restart()
            onUrlChanged: refresh.restart()
            onCaptionChanged: refresh.restart()
            onMinimizedChanged: refresh.restart()
            onActiveChanged: refresh.restart()
        }
        onObjectAdded: (i, o) => { root.rows.push(o); refresh.restart() }
        onObjectRemoved: (i, o) => { root.rows = root.rows.filter(r => r !== o); refresh.restart() }
    }
    property var rows: []
    Timer {
        id: refresh
        interval: 30
        onTriggered: {
            const a = {}, w = [];
            for (const r of root.rows) {
                if (!r) continue;
                if (r.launcher) { if (r.name.length > 0 && !r.url.endsWith(":" + r.name)) a[r.url] = r; }   // a missing program is named after its file
                else if (!r.skip) w.push(r);
            }
            root.apps = a; root.windows = w;
        }
    }
    function windowsOf(url) { return windows.filter(w => w.url === url) }
    function go(row) { launchers.requestActivate(launchers.makeModelIndex(row.index)) }
    function launch(url) { if (apps[url]) launchers.requestNewInstance(launchers.makeModelIndex(apps[url].index)) }
    function openTile(url) {
        const w = windowsOf(url);
        if (w.length > 0) go(w.find(x => !x.active) || w[0]); else launch(url);
    }
    function openWith(url, files) { if (apps[url]) launchers.requestOpenUrls(launchers.makeModelIndex(apps[url].index), files) }

    TaskManager.VirtualDesktopInfo { id: desks }
    Sessions.SessionManagement { id: session }
    P5Support.DataSource {
        id: exec
        engine: "executable"
        onNewData: source => disconnectSource(source)
        function run(cmd) { connectSource(cmd) }
    }

    Drawer { id: drawer; onVisibleChanged: if (!visible) root.drawerOwner = null }
    function showDrawer(item, title, entries) {
        if (drawerOwner === item) { drawer.visible = false; return }
        drawer.visible = false;
        drawer.title = title;
        drawer.entries = entries;
        drawer.visualParent = item;
        drawer.location = PlasmaCore.Types.BottomEdge;
        drawerOwner = item;
        drawer.visible = true;
    }

    component AppTile: Tile {
        id: t
        required property var modelData
        readonly property var app: root.apps[modelData.launcher]
        readonly property var extras: modelData.extra.filter(u => root.apps[u] !== undefined)
        visible: app !== undefined
        title: modelData.title || (app ? app.name : "")
        tip: app ? app.name : title
        icon: ""
        running: root.windowsOf(modelData.launcher).length > 0
        hasDrawer: extras.length > 0
        open: root.drawerOwner === t
        landing: root.drawerTarget === modelData.launcher
        onActivated: root.openTile(modelData.launcher)
        onDropped: urls => root.openWith(modelData.launcher, urls)
        onDrawerRequested: root.showDrawer(t, title, extras.map(u => ({ text: root.apps[u].name, icon: root.apps[u].icon, run: () => root.openTile(u), remove: () => root.takeOut(modelData.launcher, u) })))
        content: Kirigami.Icon { x: 8; y: 7; width: 48; height: 48; roundToIconSize: false; source: t.app ? t.app.icon : "" }
    }
    component Mini: Bevel {
        id: m
        property string icon
        property string label
        signal clicked()
        width: 26; height: 38
        down: ma.pressed
        Kirigami.Icon { anchors.centerIn: parent; width: 16; height: 16; source: m.icon; isMask: true; color: "#000000" }
        PlasmaCore.ToolTipArea {
            anchors.fill: parent; mainText: m.label
            MouseArea { id: ma; anchors.fill: parent; onClicked: m.clicked(); Accessible.role: Accessible.Button; Accessible.name: m.label }
        }
    }
    component Grip: Item {
        width: 11; height: 78
        Repeater {
            model: 2
            Rectangle {
                required property int index
                x: 2 + index * 4; width: 2; height: 78; color: "#555555"
                Rectangle { x: 1; width: 1; height: parent.height; color: "#ffffff" }
            }
        }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: strip.width
        Layout.preferredWidth: strip.width
        Layout.maximumWidth: strip.width
        Layout.minimumHeight: 78
        implicitWidth: strip.width
        implicitHeight: 78
        Row {
            id: strip
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Grip {}
            Tile {   // clock and calendar
                id: clock
                title: i18n("Clock")
                tip: Qt.formatDateTime(now, Qt.locale().dateFormat(Locale.LongFormat))
                property date now: new Date()
                Timer { interval: 1000; running: true; repeat: true; triggeredOnStart: true; onTriggered: clock.now = new Date() }
                content: [
                    Bevel {
                        x: 6; y: 5; width: 52; height: 17; inset: true; color: "#000000"
                        Text { anchors.fill: parent; anchors.margins: 3; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; fontSizeMode: Text.Fit; minimumPixelSize: 6
                            text: Qt.formatTime(clock.now, Qt.locale().timeFormat(Locale.ShortFormat)); color: "#7dff7d"; font.pixelSize: 11; font.bold: true }
                    },
                    Rectangle {
                        x: 12; y: 25; width: 40; height: 34; color: "#ffffff"; border.color: "#000000"
                        Rectangle { x: 1; y: 1; width: 38; height: 9; color: "#555555"
                            Text { anchors.centerIn: parent; text: Qt.formatDate(clock.now, "ddd").toUpperCase(); color: "#ffffff"; font.pixelSize: 8; font.bold: true } }
                        Text { x: 0; width: 40; y: 8; horizontalAlignment: Text.AlignHCenter; text: clock.now.getDate(); color: "#000000"; font.pixelSize: 16; font.bold: true }
                        Text { x: 0; width: 40; y: 24; horizontalAlignment: Text.AlignHCenter; text: Qt.formatDate(clock.now, "MMM").toUpperCase(); color: "#000000"; font.pixelSize: 7 }
                    }
                ]
            }
            Repeater { id: leftTiles; model: root.leftSlots; AppTile {} }

            // Workspace switch with the lock, desktop, find and exit controls
            Bevel {
                id: middle
                width: 26 * 2 + grid.width + 14; height: 78
                Column {
                    x: 3; y: 1
                    Mini { icon: "system-lock-screen-symbolic"; label: i18n("Lock Screen"); onClicked: session.lock() }
                    Mini { icon: "user-desktop-symbolic"; label: i18n("Show Desktop"); onClicked: KWindowSystem.showingDesktop = !KWindowSystem.showingDesktop }
                }
                Grid {
                    id: grid
                    x: 32; anchors.verticalCenter: parent.verticalCenter
                    rows: desks.numberOfDesktops > 1 ? 2 : 1
                    flow: Grid.LeftToRight
                    columns: Math.max(1, Math.ceil(desks.numberOfDesktops / 2))
                    spacing: 2
                    Repeater {
                        model: desks.desktopIds
                        Bevel {
                            required property int index
                            required property var modelData
                            width: 84; height: desks.numberOfDesktops > 1 ? 35 : 72
                            down: desks.currentDesktop === modelData
                            Text { anchors.fill: parent; anchors.margins: 4; text: desks.desktopNames[parent.index] || i18n("Desktop %1", parent.index + 1); color: "#000000"; elide: Text.ElideRight
                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                            MouseArea { anchors.fill: parent; onClicked: desks.requestActivate(parent.modelData)
                                onWheel: w => { const n = desks.desktopIds, i = n.indexOf(desks.currentDesktop) + (w.angleDelta.y < 0 ? 1 : -1); if (i >= 0 && i < n.length) desks.requestActivate(n[i]) }
                                Accessible.role: Accessible.Button; Accessible.name: desks.desktopNames[parent.index] || i18n("Desktop %1", parent.index + 1) }
                        }
                    }
                }
                Column {
                    x: parent.width - 29; y: 1
                    Mini { icon: "system-shutdown-symbolic"; label: i18n("Log Out"); onClicked: session.requestLogoutPrompt() }
                    Mini { icon: "search-symbolic"; label: i18n("Find"); onClicked: exec.run("krunner") }
                }
            }

            Repeater { id: rightTiles; model: root.rightSlots; AppTile {} }
            Tile {
                id: windowsTile
                title: i18n("Windows")
                tip: i18np("1 open window", "%1 open windows", root.windows.length)
                icon: "preferences-system-windows"
                hasDrawer: root.windows.length > 0
                open: root.drawerOwner === windowsTile
                onActivated: if (hasDrawer) drawerRequested()
                onDrawerRequested: root.showDrawer(windowsTile, title, root.windows.map(w => ({ text: w.minimized ? "(" + w.caption + ")" : w.caption, icon: w.icon, run: () => root.go(w) })))
            }
            Tile {
                title: i18n("Recycler")
                icon: "user-trash"
                onActivated: Qt.openUrlExternally("trash:/")
                onDropped: urls => exec.run("kioclient move " + urls.map(u => "'" + String(u).replace(/'/g, "'\\''") + "'").join(" ") + " trash:/")
            }
            Grip {}
        }
        MouseArea {     // notes which tile a right click is on, then lets Plasma open the menu
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            onPressed: e => {
                let t = null;
                for (const side of [leftTiles, rightTiles]) for (let i = 0; i < side.count; i++) {
                    const o = side.itemAt(i);
                    if (o && o.visible && e.x >= o.x && e.x < o.x + o.width) t = { title: o.title, launcher: o.modelData.launcher };
                }
                root.aimed = t; e.accepted = false;
            }
        }
        DropArea {      // a button from the taskbar
            id: landing
            anchors.fill: parent
            keys: ["text/x-orgkdeplasmataskmanager_taskurl"]
            property bool onLeft: true
            property int index: 0
            property real mark: 0
            function aim(x, y) {
                root.drawerTarget = "";
                if (y < strip.y + 14) for (const side of [leftTiles, rightTiles]) for (let i = 0; i < side.count; i++) {
                    const o = side.itemAt(i);
                    if (o && o.visible && x >= o.x && x < o.x + o.width) { root.drawerTarget = o.modelData.launcher; return }
                }
                onLeft = x < middle.x + middle.width / 2;
                const side = onLeft ? leftTiles : rightTiles;
                index = side.count; mark = onLeft ? middle.x : windowsTile.x;
                for (let i = 0; i < side.count; i++) {
                    const o = side.itemAt(i);
                    if (o && o.visible && x < o.x + o.width / 2) { index = i; mark = o.x; break }
                }
            }
            onEntered: d => aim(d.x, d.y)
            onPositionChanged: d => aim(d.x, d.y)
            onExited: root.drawerTarget = ""
            onDropped: d => {
                const url = root.launcherOf(d.getDataAsString(keys[0]));
                const owner = root.drawerTarget;
                root.drawerTarget = "";
                if (url.length === 0) return;
                if (owner.length > 0) root.putAway(owner, url); else root.place(url, onLeft, index);
                d.accept(Qt.CopyAction);
            }
            Rectangle { visible: landing.containsDrag && root.drawerTarget === ""; x: landing.mark - 3; width: 5; height: parent.height; color: "#ffffff"; border.color: "#000000" }
        }
    }
}
