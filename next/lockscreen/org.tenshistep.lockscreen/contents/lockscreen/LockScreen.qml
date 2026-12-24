import QtQuick
import org.kde.kscreenlocker as Locker
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import org.kde.plasma.private.sessions
import org.kde.plasma.workspace.components as Workspace

// The OPENSTEP login window again, as Plasma's lock screen. kscreenlocker_greet loads this
// file and provides `authenticator` and `kscreenlocker_userName`. If it cannot be loaded,
// the locker shows its own plain window instead, so a mistake here never locks anyone out.
Rectangle {
    id: root
    color: "#555577"
    implicitWidth: 800; implicitHeight: 600

    // Names the locker looks for.
    property bool viewVisible: false
    property bool suspendToRamSupported: false
    property bool suspendToDiskSupported: false
    signal suspendToRam()
    signal suspendToDisk()
    signal clearPassword()

    readonly property string face: "Nimbus Sans"
    readonly property real k: height >= 2000 ? 2 : 1
    property bool awake: false
    property bool keyboard: false     // the on-screen keyboard is wanted
    property bool waiting: false      // a wrong password was just entered
    property bool open: false         // unlocked without a password; needs one more click
    property string note

    function wake() { awake = true; idle.restart() }
    function submit() {
        if (open) { Qt.quit(); return }
        if (!awake || waiting) return
        authenticator.respond(pass.text)
    }
    function wipe() { Shared.password = "" }
    onAwakeChanged: authenticator.startAuthenticating()
    onClearPassword: wipe()

    Connections {
        target: authenticator
        function onFailed(kind) {
            if (kind !== 0) return      // fingerprint and smartcard readers report below
            root.note = "Login incorrect"; root.waiting = true
            shake.start(); retry.restart()
        }
        function onSucceeded() {
            if (authenticator.hadPrompt) Qt.quit();
            else { root.open = true; root.wake(); unlock.forceActiveFocus() }
        }
        function onInfoMessageChanged() { if (authenticator.infoMessage) root.note = authenticator.infoMessage }
        function onErrorMessageChanged() { if (authenticator.errorMessage) root.note = authenticator.errorMessage }
        function onPromptForSecretChanged() { pass.forceActiveFocus() }
        function onNoninteractiveError(kind, from) { if (from.errorMessage) root.note = from.errorMessage }
        function onNoninteractiveInfo(kind, from) { if (from.infoMessage) root.note = from.infoMessage }
    }
    SessionManagement { id: session; onAboutToSuspend: root.wipe() }
    KeyboardIndicator.KeyState { id: caps; key: Qt.Key_CapsLock }

    Timer { id: retry; interval: 3000; onTriggered: { root.waiting = false; root.note = ""; root.wipe(); pass.forceActiveFocus(); authenticator.startAuthenticating() } }
    Timer { id: idle; interval: 10000; onTriggered: pass.text.length > 0 || root.open ? restart() : root.awake = false }

    // Everything but the clock goes away when nobody is there, and any key or movement brings
    // it back. The key that wakes the screen already counts as part of the password.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onPositionChanged: root.wake()
        onPressed: root.wake()
    }
    MouseArea {   // while asleep this covers the hidden buttons, so that a click only wakes
        z: 1
        anchors.fill: parent
        visible: !root.awake
        hoverEnabled: true
        cursorShape: Qt.BlankCursor
        property bool moved: false
        onVisibleChanged: moved = false
        onPositionChanged: { if (moved) root.wake(); moved = true }
        onPressed: root.wake()
    }
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Escape) { root.wipe(); root.awake = false; e.accepted = true }
        else root.wake()
    }

    Loader { active: !Qt.platform.pluginName.includes("wayland"); source: "QtKeyboardOff.qml" }
    FocusScope {
        id: stage       // everything, laid out at normal size and enlarged as a whole
        width: Math.floor(root.width / root.k); height: Math.floor(root.height / root.k)
        scale: root.k; transformOrigin: Item.TopLeft
        focus: true

    ClockTile {
        x: Math.floor((parent.width - width) / 2)
        y: panel.y - height - 24
        fontFamily: root.face
        // "Show clock" in System Settings, and only where there is room for it.
        visible: y >= 8 && (typeof config === "undefined" || !config || config.alwaysShowClock !== false)
    }
    Keyboard {
        id: board
        x: Math.floor((parent.width - width) / 2)
        y: parent.height - height - 16
        fontFamily: root.face
        // Shrinks to fit a narrow screen, such as a phone or tablet held upright.
        scale: Math.min(1, parent.width / (width + 16)); transformOrigin: Item.Bottom
        visible: root.awake && root.keyboard && !root.open
        onTouched: { root.wake(); pass.forceActiveFocus() }
        onTyped: c => { if (!root.waiting) pass.insert(c) }
        onErase: if (!root.waiting) pass.erase()
        onEnter: root.submit()
    }
    FocusScope {
        id: panel
        width: 462; height: 260
        x: Math.floor((parent.width - width) / 2) + nudge
        // The login window's place, or higher if the keyboard would cover it.
        y: Math.max(0, Math.min(Math.floor((parent.height - height) / 2), board.visible ? board.y - height - 16 : parent.height))
        property real nudge: 0
        focus: true
        opacity: root.awake ? 1 : 0     // not `visible`: the field must keep the keyboard
        Image { anchors.fill: parent; source: "panel.png" }

        SequentialAnimation {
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
        Text { x: 122; y: 97; width: 312; height: 30; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; textFormat: Text.PlainText
            text: kscreenlocker_userName; color: "#000000"; font.family: root.face; font.pixelSize: 17 }
        Label { x: 4; y: 131; text: "Password"; visible: !root.open }
        Field {
            id: pass
            x: 114; y: 131; fontFamily: root.face; focus: true; visible: !root.open
            echoMode: TextInput.Password; readOnly: root.waiting
            onAccepted: root.submit()
            KeyNavigation.tab: layout.visible ? layout : keys
            text: Shared.password
            onTextChanged: { if (Shared.password !== text) Shared.password = text; if (text.length > 0) root.wake() }
            Connections { target: Shared; function onPasswordChanged() { if (pass.text !== Shared.password) pass.text = Shared.password } }
        }

        Text { x: 18; y: 166; width: 300; height: 40; color: "#000000"; font.family: root.face; font.pixelSize: 12
            wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; verticalAlignment: Text.AlignBottom; textFormat: Text.PlainText
            text: root.note ? root.note : caps.locked ? "Caps Lock is on"
                : authenticator.authenticatorTypes & Locker.Authenticator.Fingerprint ? "or use the fingerprint reader"
                : authenticator.authenticatorTypes & Locker.Authenticator.Smartcard ? "or use your smartcard" : "" }

        // Keyboard layout, only where there is a choice of them.
        Item {
            id: layout
            x: 18; y: 212; width: 160; height: 22
            visible: switcher.hasMultipleKeyboardLayouts
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: "Keyboard layout"
            function next() { switcher.keyboardLayout.switchToNextLayout() }
            Workspace.KeyboardLayoutSwitcher { id: switcher; anchors.fill: parent; acceptedButtons: Qt.NoButton }
            Rectangle { width: parent.width; height: 1; color: "#dddddd" }
            Rectangle { width: 1; height: parent.height; color: "#dddddd" }
            Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: "#111111" }
            Rectangle { x: parent.width - 1; width: 1; height: parent.height; color: "#111111" }
            Rectangle { x: parent.width - 18; y: 8; width: 10; height: 6; color: "#aaaaaa"; border.color: "#222222" }
            Rectangle { anchors.fill: parent; anchors.margins: 3; color: "transparent"; border.color: "#333333"; visible: parent.activeFocus }
            Text { x: 7; width: parent.width - 28; height: parent.height; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                text: switcher.layoutNames.longName; color: "#000000"; font.family: root.face; font.pixelSize: 11 }
            MouseArea { anchors.fill: parent; onClicked: { layout.next(); pass.forceActiveFocus() } }
            Keys.onSpacePressed: next()
            KeyNavigation.tab: keys
        }

        Row {
            x: 443 - width; y: 190; spacing: 8
            PanelButton { id: keys; label: "Keys"; Accessible.name: "On-screen keyboard"; fontFamily: root.face; visible: !root.open; onClicked: { root.keyboard = !root.keyboard; root.wake(); pass.forceActiveFocus() } KeyNavigation.tab: sleep; glyph: Glyph { kind: "keyboard" } }
            PanelButton { id: sleep; label: "Sleep"; fontFamily: root.face; visible: root.suspendToRamSupported && !root.open; onClicked: root.suspendToRam(); KeyNavigation.tab: change; glyph: Glyph { kind: "power" } }
            PanelButton { id: change; label: "Switch"; fontFamily: root.face; visible: session.canSwitchUser && !root.open; onClicked: session.switchUser(); KeyNavigation.tab: pass; glyph: Glyph { kind: "restart" } }
            PanelButton { id: unlock; label: "Unlock"; fontFamily: root.face; visible: root.open; onClicked: root.submit(); glyph: Glyph { kind: "restart" } }
        }
    }
    }
    Component.onCompleted: pass.forceActiveFocus()
}
