import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore

// One front panel slot: a drawer button on top of a 64 px NeXT tile.
Item {
    id: tile
    property string title
    property string icon
    property bool running: true
    property bool hasDrawer: false
    property bool open: false
    property bool landing: false      // a taskbar button is held over the drawer button
    property alias content: slot.data
    property string tip: title
    signal activated()
    signal drawerRequested()
    signal dropped(var urls)
    width: 64; height: 78

    Bevel {
        width: 64; height: 13
        down: drawerArea.pressed || tile.open || tile.landing
        Arrow { anchors.centerIn: parent; up: !tile.open; ink: tile.hasDrawer || tile.landing ? "#000000" : "#999999" }
        MouseArea {
            id: drawerArea
            anchors.fill: parent
            enabled: tile.hasDrawer
            onClicked: tile.drawerRequested()
            Accessible.role: Accessible.Button
            Accessible.name: i18n("Open %1 drawer", tile.title)
        }
    }
    Plate {
        y: 14
        down: area.pressed
        Kirigami.Icon {
            visible: tile.icon.length > 0
            source: tile.icon
            width: 48; height: 48
            x: 8; y: 7
            roundToIconSize: false
        }
        Item { id: slot; anchors.fill: parent }
        Row {   // the Dock's "not running" ellipsis
            visible: !tile.running
            x: 5; y: 57; spacing: 2
            Repeater { model: 3; Rectangle { width: 2; height: 2; color: "#000000" } }
        }
        PlasmaCore.ToolTipArea {
            anchors.fill: parent
            mainText: tile.tip
            MouseArea {
                id: area
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                onClicked: tile.activated()
                Accessible.role: Accessible.Button
                Accessible.name: tile.tip
                Accessible.onPressAction: tile.activated()
            }
        }
        DropArea { anchors.fill: parent; onDropped: drop => { if (drop.hasUrls) tile.dropped(drop.urls) } }
    }
}
