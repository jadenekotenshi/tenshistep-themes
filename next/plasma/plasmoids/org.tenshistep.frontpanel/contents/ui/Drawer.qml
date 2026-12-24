import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore

// Subpanel: slides up over its tile, laid out like a NeXT menu.
PlasmaCore.Dialog {
    id: drawer
    property string title
    property var entries: []           // [{text, icon, run}]
    location: PlasmaCore.Types.Floating
    type: PlasmaCore.Dialog.PopupMenu
    flags: Qt.WindowStaysOnTopHint
    backgroundHints: PlasmaCore.Types.NoBackground
    hideOnWindowDeactivate: true
    mainItem: Rectangle {
        width: 190; height: body.height + 2
        color: "#000000"
        Column {
            id: body
            x: 1; y: 1; width: parent.width - 2
            Rectangle {
                width: parent.width; height: 22; color: "#000000"
                Rectangle { width: parent.width; height: 1; color: "#aaaaaa" }
                Rectangle { width: 1; height: parent.height; color: "#aaaaaa" }
                Text { anchors.fill: parent; anchors.leftMargin: 7; verticalAlignment: Text.AlignVCenter; text: drawer.title; color: "#ffffff"; font.bold: true; elide: Text.ElideRight }
            }
            Repeater {
                model: drawer.entries
                Bevel {
                    required property var modelData
                    width: body.width; height: 36
                    down: hit.containsMouse
                    Kirigami.Icon { x: 6; y: 2; width: 32; height: 32; source: parent.modelData.icon }
                    Text { x: 46; width: parent.width - 52; height: parent.height; verticalAlignment: Text.AlignVCenter; text: parent.modelData.text; color: "#000000"; elide: Text.ElideRight }
                    MouseArea {
                        id: hit; anchors.fill: parent; hoverEnabled: true
                        onClicked: { drawer.visible = false; parent.modelData.run() }
                        Accessible.role: Accessible.MenuItem
                        Accessible.name: parent.modelData.text
                    }
                }
            }
        }
    }
}
