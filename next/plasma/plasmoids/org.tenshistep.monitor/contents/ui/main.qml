import QtQuick
import QtQuick.Layouts
import org.kde.ksvg as KSvg
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support

// System monitors as Dock tiles. The dockapps below them belong to a program of their own,
// tenshistep-dock, because no Plasma panel can hold X11 windows. This widget starts it, keeps it
// lined up with the panel, and takes it along when it goes.
PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    function shown(name) { return !Plasmoid.configuration.hidden.includes(name) }
    function flip(name) { const h = Plasmoid.configuration.hidden; Plasmoid.configuration.hidden = h.includes(name) ? h.filter(n => n !== name) : h.concat([name]) }
    component Switch: PlasmaCore.Action { property string name; checkable: true; checked: root.shown(name); enabled: !checked || Plasmoid.configuration.hidden.length < 3; onTriggered: root.flip(name) }
    Plasmoid.contextualActions: [
        Switch { name: "cpu"; text: i18n("Processor") },
        Switch { name: "memory"; text: i18n("Memory") },
        Switch { name: "network"; text: i18n("Network") },
        Switch { name: "disk"; text: i18n("Disk") },
        PlasmaCore.Action { text: i18n("Add Dockapp…"); icon.name: "list-add"; onTriggered: exec.run("tenshistep-dock add") }
    ]
    P5Support.DataSource {
        id: exec
        engine: "executable"
        onNewData: source => disconnectSource(source)
        // Plasma ignores a command that is running already, and the first "place" runs as long as the dock
        // does. So number them, as a comment for the shell, or the dock could never go back to where it began.
        property int count: 0
        function run(cmd) { connectSource(cmd + " #" + ++count) }
    }
    function rate(bytes) {         // short enough for a tile
        const u = ["", "K", "M", "G"]; let v = Number(bytes) || 0, i = 0;
        while (v >= 999.5 && i < 3) { v /= 1024; i++ }
        return (v < 9.95 && i > 0 ? v.toFixed(1) : Math.round(v)) + u[i];
    }

    fullRepresentation: Item {
        id: column
        Layout.minimumHeight: tiles.height; Layout.preferredHeight: tiles.height; Layout.maximumHeight: tiles.height
        Layout.minimumWidth: 64
        implicitWidth: 64; implicitHeight: tiles.height
        Column {
            id: tiles
            anchors.horizontalCenter: parent.horizontalCenter
            component Monitor: Graph { onActivated: exec.run("plasma-systemmonitor") }
            Monitor {
                visible: root.shown("cpu"); label: i18n("CPU"); first: "cpu/all/user"; second: "cpu/all/system"; full: 100
                reading: Math.round((Number(one.value) || 0) + (Number(two.value) || 0)) + "%"
                tip: i18n("Processor: programs %1, system %2", one.formattedValue, two.formattedValue)
            }
            Monitor {
                visible: root.shown("memory"); label: i18n("MEM"); first: "memory/physical/usedPercent"; full: 100
                reading: Math.round(Number(one.value) || 0) + "%"; tip: i18n("Memory: %1 in use", one.formattedValue)
            }
            Monitor {
                visible: root.shown("network"); label: i18n("NET"); first: "network/all/download"; second: "network/all/upload"
                reading: root.rate((Number(one.value) || 0) + (Number(two.value) || 0)); tip: i18n("Network: %1 in, %2 out", one.formattedValue, two.formattedValue)
            }
            Monitor {
                visible: root.shown("disk"); label: i18n("DISK"); first: "disk/all/read"; second: "disk/all/write"
                reading: root.rate((Number(one.value) || 0) + (Number(two.value) || 0)); tip: i18n("Disk: %1 read, %2 written", one.formattedValue, two.formattedValue)
            }
        }
        // Tell the dock where this panel ends.
        readonly property var panel: Window.window
        readonly property bool metal: KSvg.ImageSet.imageSetName === "TenshiSTEP-Metal"
        onMetalChanged: soon.restart()
        readonly property rect screen: Plasmoid.containment.screenGeometry
        function tell() {
            if (!panel || screen.width <= 0) return;
            // On Wayland KWin puts this panel below one along the top without telling Plasma, which still says 0.
            const start = Qt.platform.pluginName === "wayland" ? Math.max(panel.y - screen.y, Plasmoid.containment.availableScreenRect.y) : panel.y - screen.y;
            const end = start + panel.height;
            exec.run(["tenshistep-dock place", screen.x, screen.y, screen.width, screen.height, end, panel.width, metal ? 1 : 0].map(v => typeof v === "number" ? Math.round(v) : v).join(" "));
        }
        Timer { id: soon; interval: 400; running: true; onTriggered: column.tell() }
        onScreenChanged: soon.restart()
        Connections { target: Plasmoid.containment; function onAvailableRelativeScreenRectChanged() { soon.restart() } }
        Connections {
            target: column.panel
            function onHeightChanged() { soon.restart() }
            function onYChanged() { soon.restart() }
            function onWidthChanged() { soon.restart() }
        }
    }
}
