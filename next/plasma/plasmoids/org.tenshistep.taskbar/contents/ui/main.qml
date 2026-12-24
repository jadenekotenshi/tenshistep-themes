import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager

// One button per window on this workspace.
PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    TaskManager.VirtualDesktopInfo { id: desks }
    TaskManager.ActivityInfo { id: activities }
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortManual
        filterByVirtualDesktop: true
        virtualDesktop: desks.currentDesktop
        filterByActivity: true
        activity: activities.currentActivity
    }

    fullRepresentation: Item {
        id: bar
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumWidth: 200
        implicitHeight: 28
        readonly property int gap: 2
        readonly property int each: Math.max(24, Math.min(180, Math.floor((width - 4 + gap) / Math.max(1, tasks.count)) - gap))

        // What is being dragged lives here, because a button can vanish in mid-drag.
        Item {
            id: carried
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction
            Drag.hotSpot: Qt.point(24, 24)
        }
        // Keep this panel from taking the drop itself.
        function inhibitDrop(on) {
            for (let i = bar; i; i = i.parent) if (i.appletRequestsInhibitDnD !== undefined) i.appletRequestsInhibitDnD = on;
        }

        Row {
            x: 2; anchors.verticalCenter: parent.verticalCenter
            spacing: bar.gap
            Repeater {
                model: tasks
                Bevel {
                    id: button
                    required property int index
                    required property var model
                    readonly property var at: tasks.makeModelIndex(index)
                    readonly property string caption: model.display || model.AppName || ""
                    readonly property string launcher: String(model.LauncherUrlWithoutIcon || "")
                    width: bar.each; height: 24
                    down: model.IsActive === true || tap.pressed

                    Kirigami.Icon { id: icon; x: 4; y: 4; width: 16; height: 16; source: button.model.decoration }
                    Text {
                        x: 24; width: parent.width - 30; height: 23; verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight; textFormat: Text.PlainText; color: "#000000"
                        font.bold: button.model.IsDemandingAttention === true
                        text: button.model.IsMinimized === true ? "(" + button.caption + ")" : button.caption
                    }

                    function press() {
                        if (model.IsActive === true) tasks.requestToggleMinimized(at); else tasks.requestActivate(at);
                    }
                    // Where the window shrinks to when it is minimized.
                    function publish() {
                        if (!tasks) return;      // called late, after the window has closed
                        const p = button.mapToGlobal(0, 0);
                        tasks.requestPublishDelegateGeometry(at, Qt.rect(p.x, p.y, width, height), button);
                    }
                    onXChanged: Qt.callLater(publish)
                    onWidthChanged: Qt.callLater(publish)
                    Component.onCompleted: Qt.callLater(publish)

                    TapHandler { id: tap; acceptedButtons: Qt.LeftButton; onTapped: button.press() }
                    TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: tasks.requestNewInstance(button.at) }
                    TapHandler {
                        acceptedButtons: Qt.RightButton; gesturePolicy: TapHandler.WithinBounds
                        onPressedChanged: if (pressed) menu.openRelative()
                    }
                    DragHandler {
                        id: drag
                        target: null
                        acceptedButtons: Qt.LeftButton
                        enabled: button.launcher.length > 0
                        grabPermissions: PointerHandler.CanTakeOverFromHandlersOfDifferentType
                        onActiveChanged: {
                            if (!active) { carried.Drag.active = false; bar.inhibitDrop(false); return }
                            icon.grabToImage(picture => {
                                if (!drag.active) return;
                                bar.inhibitDrop(true);
                                carried.Drag.imageSource = picture.url;
                                // The name Plasma's own task manager uses, so either can feed the front panel.
                                carried.Drag.mimeData = { "text/x-orgkdeplasmataskmanager_taskurl": button.launcher };
                                carried.Drag.active = true;
                            }, Qt.size(48, 48));
                        }
                    }
                    // Holding a dragged file over a button brings its window forward.
                    DropArea {
                        anchors.fill: parent; keys: ["text/uri-list"]
                        Timer { interval: 500; running: parent.containsDrag; onTriggered: tasks.requestActivate(button.at) }
                        onDropped: d => d.accepted = false
                    }
                    PlasmaExtras.Menu {
                        id: menu
                        visualParent: button
                        placement: PlasmaExtras.Menu.BottomPosedLeftAlignedPopup
                        PlasmaExtras.MenuItem { text: button.model.IsMinimized === true ? i18n("Restore") : i18n("Miniaturize"); enabled: button.model.IsMinimizable === true; onClicked: tasks.requestToggleMinimized(button.at) }
                        PlasmaExtras.MenuItem { text: i18n("Zoom"); enabled: button.model.IsMaximizable === true; onClicked: tasks.requestToggleMaximized(button.at) }
                        PlasmaExtras.MenuItem { text: i18n("New Window"); enabled: button.launcher.length > 0; onClicked: tasks.requestNewInstance(button.at) }
                        PlasmaExtras.MenuItem { text: i18n("Close"); enabled: button.model.IsClosable === true; onClicked: tasks.requestClose(button.at) }
                    }
                    PlasmaCore.ToolTipArea { anchors.fill: parent; mainText: button.caption }
                    Accessible.role: Accessible.Button
                    Accessible.name: caption
                    Accessible.onPressAction: press()
                }
            }
        }
    }
}
