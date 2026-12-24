import QtQuick
import QtQuick.Window
import SddmComponents 2.0 as Sddm

Rectangle {
    id: root
    color: config.background || "#555577"
    readonly property string face: config.font || "Nimbus Sans"
    // Same place and scale as the firmware and Plymouth panels, so nothing jumps.
    readonly property real k: height >= 2000 ? 2 : 1
    readonly property bool preview: config.preview === "true"   // show the power buttons in test mode
    property int sessionIndex: sessionModel.lastIndex
    property var sessionNames: []
    property bool keyboard: false       // the on-screen keyboard is wanted
    property Item typing: pass          // the field it types into: whichever was used last

    // SDDM opens one window per screen and says once, in `primaryScreen`, which has the panel.
    // Work it out here instead, so the panel moves when the main monitor is unplugged. Qt lists
    // the main screen first.
    readonly property var first: Qt.application.screens[0]
    readonly property bool main: Qt.application.screens.length < 2 || Screen.name === first.name
    // On mirrored screens the windows lie on top of each other: hide the ones without the panel.
    readonly property bool covering: !main && Screen.virtualX < first.virtualX + first.width && first.virtualX < Screen.virtualX + Screen.width
        && Screen.virtualY < first.virtualY + first.height && first.virtualY < Screen.virtualY + Screen.height
    readonly property bool shown: Window.visibility !== Window.Hidden
    onCoveringChanged: Qt.callLater(uncover)
    onShownChanged: Qt.callLater(uncover)
    function uncover() { if (Window.window && Window.window.visible === covering) Window.window.visible = !covering }

    // SDDM runs without a window manager, so when a covering window closes nobody passes the
    // keyboard on, and typing would go nowhere until a click. Take it back.
    Timer {
        interval: 300; repeat: true
        running: root.main && Qt.application.screens.length > 1 && root.shown && !root.Window.active
        onTriggered: if (root.Window.window) root.Window.window.requestActivate()
    }

    Instantiator {
        model: sessionModel
        delegate: QtObject { required property string name }
        onObjectAdded: (i, o) => { const n = root.sessionNames.slice(); n[i] = o.name; root.sessionNames = n }
    }
    function login() { message.text = ""; sddm.login(user.text, pass.text, sessionIndex) }

    Connections {
        target: sddm
        function onLoginFailed() { pass.text = ""; message.text = "Login incorrect"; shake.start(); pass.forceActiveFocus() }
        function onInformationMessage(m) { message.text = m }
    }

    Item {
        id: panel
        width: 462; height: 260
        x: Math.floor((parent.width - width) / 2) + nudge
        // Centred, or higher if the keyboard would cover it; enlarged around its middle.
        y: Math.max((root.k - 1) * height / 2, Math.min(Math.floor((parent.height - height) / 2),
            board.visible ? board.upperEdge - 16 * root.k - (root.k + 1) * height / 2 : parent.height))
        property real nudge: 0
        scale: root.k
        visible: root.main
        Image { anchors.fill: parent; source: "panel.png" }

        SequentialAnimation {   // the login window shakes its head, as it always did
            id: shake
            loops: 3
            NumberAnimation { target: panel; property: "nudge"; to: 14; duration: 45 }
            NumberAnimation { target: panel; property: "nudge"; to: -14; duration: 90 }
            NumberAnimation { target: panel; property: "nudge"; to: 0; duration: 45 }
        }

        component Label: Item {
            property string text
            width: 104; height: 30
            Text { x: 1; y: 1; width: 104; height: 30; text: parent.text; color: "#e6e6e6"; font.family: root.face; font.pixelSize: 17; horizontalAlignment: Text.AlignRight; verticalAlignment: Text.AlignVCenter }
            Text { width: 104; height: 30; text: parent.text; color: "#000000"; font.family: root.face; font.pixelSize: 17; horizontalAlignment: Text.AlignRight; verticalAlignment: Text.AlignVCenter }
        }
        Label { x: 4; y: 97; text: "Name" }
        Label { x: 4; y: 131; text: "Password" }
        Field { id: user; x: 114; y: 97; fontFamily: root.face; text: userModel.lastUser; KeyNavigation.tab: pass; onAccepted: pass.forceActiveFocus(); onActiveFocusChanged: if (activeFocus) root.typing = user }
        Field { id: pass; x: 114; y: 131; fontFamily: root.face; echoMode: TextInput.Password; KeyNavigation.tab: sessionButton; KeyNavigation.backtab: user; onAccepted: root.login(); onActiveFocusChanged: if (activeFocus) root.typing = pass }

        // Session choice: small pop-up in the space the original leaves empty.
        Item {
            id: sessionButton
            x: 18; y: 212; width: 160; height: 22
            activeFocusOnTab: true
            KeyNavigation.tab: keys
            Accessible.role: Accessible.ComboBox
            Accessible.name: "Session"
            function next(d) { const n = root.sessionNames.length; if (n > 0) root.sessionIndex = (root.sessionIndex + d + n) % n }
            Rectangle { width: parent.width; height: 1; color: "#dddddd" }
            Rectangle { width: 1; height: parent.height; color: "#dddddd" }
            Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: "#111111" }
            Rectangle { x: parent.width - 1; width: 1; height: parent.height; color: "#111111" }
            Rectangle { x: parent.width - 18; y: 8; width: 10; height: 6; color: "#aaaaaa"; border.color: "#222222" }
            Rectangle { anchors.fill: parent; anchors.margins: 3; color: "transparent"; border.color: "#333333"; visible: parent.activeFocus }
            Text { x: 7; width: parent.width - 28; height: parent.height; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                text: root.sessionNames[root.sessionIndex] || "Default session"; color: "#000000"; font.family: root.face; font.pixelSize: 11 }
            MouseArea { anchors.fill: parent; onClicked: sessionButton.next(1); onWheel: w => sessionButton.next(w.angleDelta.y < 0 ? 1 : -1) }
            Keys.onUpPressed: next(-1)
            Keys.onDownPressed: next(1)
            Keys.onSpacePressed: next(1)
        }
        Text { id: message; x: 18; y: 184; width: 170; color: "#000000"; font.family: root.face; font.pixelSize: 12; elide: Text.ElideRight
            text: keyboard.capsLock ? "Caps Lock is on" : "" }

        PanelButton { id: keys; x: power.visible ? restart.visible ? 277 : 335 : restart.visible ? 277 : 393; y: 190; label: "Keys"; Accessible.name: "On-screen keyboard"; fontFamily: root.face
            onClicked: { root.keyboard = !root.keyboard; root.typing.forceActiveFocus() } KeyNavigation.tab: restart; glyph: Glyph { kind: "keyboard" } }
        PanelButton { id: restart; x: 335; y: 190; label: "Restart"; fontFamily: root.face; visible: sddm.canReboot || root.preview; onClicked: sddm.reboot(); KeyNavigation.tab: power; glyph: Glyph { kind: "restart" } }
        PanelButton { id: power; x: 393; y: 190; label: "Power"; fontFamily: root.face; visible: sddm.canPowerOff || root.preview; onClicked: sddm.powerOff(); KeyNavigation.tab: user; glyph: Glyph { kind: "power" } }
    }
    Loader { source: "QtKeyboardOff.qml" }
    Keyboard {
        id: board
        readonly property real upperEdge: y + height * (1 - scale)
        x: Math.floor((parent.width - width) / 2)
        y: parent.height - height - 16 * root.k
        scale: Math.min(root.k, parent.width / (width + 16)); transformOrigin: Item.Bottom
        fontFamily: root.face
        visible: root.keyboard && root.main
        onTouched: if (!root.typing.activeFocus) root.typing.forceActiveFocus()
        onTyped: c => root.typing.insert(c)
        onErase: root.typing.erase()
        onEnter: root.typing.accepted()
    }
    Component.onCompleted: user.text.length > 0 ? pass.forceActiveFocus() : user.forceActiveFocus()
}
