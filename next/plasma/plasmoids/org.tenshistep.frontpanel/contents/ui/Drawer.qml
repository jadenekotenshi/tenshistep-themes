import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore

// Subpanel: slides up over its tile, laid out like a NeXT menu.
PlasmaCore.Dialog {
    id: drawer
    property string title
    property var entries: []           // [{text, icon, run, remove}], remove only where the entry can be taken out
    property int removing: -1         // the entry last right-clicked, which now offers to go
    location: PlasmaCore.Types.Floating
    type: PlasmaCore.Dialog.PopupMenu
    flags: Qt.WindowStaysOnTopHint
    backgroundHints: PlasmaCore.Types.NoBackground
    hideOnWindowDeactivate: true
    onVisibleChanged: removing = -1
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
                    id: entry
                    required property int index
                    required property var modelData
                    readonly property bool leaving: drawer.removing === index
                    readonly property string label: leaving ? i18n("Remove %1", modelData.text) : modelData.text
                    width: body.width; height: 36
                    down: hit.containsMouse
                    Kirigami.Icon { x: 6; y: 2; width: 32; height: 32; source: entry.leaving ? "list-remove" : entry.modelData.icon }
                    Text { x: 46; width: parent.width - 52; height: parent.height; verticalAlignment: Text.AlignVCenter; text: entry.label; color: "#000000"; elide: Text.ElideRight }
                    MouseArea {
                        id: hit; anchors.fill: parent; hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: e => {
                            if (e.button === Qt.RightButton) { drawer.removing = entry.modelData.remove && !entry.leaving ? entry.index : -1; return }
                            const act = entry.leaving ? entry.modelData.remove : entry.modelData.run;
                            drawer.visible = false; act();
                        }
                        Accessible.role: Accessible.MenuItem
                        Accessible.name: entry.label
                    }
                }
            }
        }
    }
}
