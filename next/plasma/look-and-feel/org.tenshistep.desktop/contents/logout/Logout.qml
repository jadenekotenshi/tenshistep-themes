import QtQuick
import org.kde.coreaddons as KCoreAddons
import org.kde.plasma.private.sessions

// An OPENSTEP alert panel as Plasma's logout screen. ksmserver-logout-greeter loads this file,
// one window per screen, and provides sdtype, ShutdownType, maysd, canLogout, spdMethods,
// softwareUpdatePending, rebootToFirmwareSetup, rebootToBootLoaderMenu and screenGeometry.
// If it cannot be loaded, Plasma shows its own screen instead.
Rectangle {
    id: root
    // Solid, like the login window's. Plasma asks KWin to blur and darken whatever shows through
    // this window, which leaves the desktop nearly black, and a theme cannot turn that off.
    color: "#555577"
    width: screenGeometry.width; height: screenGeometry.height

    signal logoutRequested()
    signal haltRequested()
    signal haltUpdateRequested()
    signal suspendRequested(int spdMethod)
    signal rebootRequested()
    signal rebootRequested2(int opt)
    signal rebootUpdateRequested()
    signal cancelRequested()
    signal lockScreenRequested()
    signal cancelSoftwareUpdateRequested()

    readonly property color backgroundColor: color   // Plasma asks for it
    readonly property string face: "Nimbus Sans"
    readonly property string plasma: "plasma_lookandfeel_org.kde.lookandfeel"   // so Plasma's translations apply
    readonly property real k: height >= 2000 ? 2 : 1
    readonly property bool all: sdtype === ShutdownType.ShutdownTypeDefault
    readonly property bool restarting: sdtype === ShutdownType.ShutdownTypeReboot
    readonly property bool halting: sdtype === ShutdownType.ShutdownTypeHalt
    readonly property bool leaving: !all && !restarting && !halting
    property bool done: false

    function act() {
        if (done) return;
        done = true;
        if (restarting) softwareUpdatePending ? rebootUpdateRequested() : rebootRequested();
        else if (halting) softwareUpdatePending ? haltUpdateRequested() : haltRequested();
        else logoutRequested();
    }
    function countdown() {
        const n = Countdown.remaining;
        if (restarting) return softwareUpdatePending
            ? i18ndp(plasma, "Installing software updates and restarting in 1 second", "Installing software updates and restarting in %1 seconds", n)
            : i18ndp(plasma, "Restarting in 1 second", "Restarting in %1 seconds", n);
        if (halting) return softwareUpdatePending
            ? i18ndp(plasma, "Installing software updates and shutting down in 1 second", "Installing software updates and shutting down in %1 seconds", n)
            : i18ndp(plasma, "Shutting down in 1 second", "Shutting down in %1 seconds", n);
        return i18ndp(plasma, "Logging out in 1 second", "Logging out in %1 seconds", n);
    }

    KCoreAddons.KUser { id: user }
    SessionsModel { id: sessions; includeUnusedSessions: false }
    Shortcut { sequence: "Escape"; onActivated: root.cancelRequested() }
    // Only the main screen's panel acts when the time is up, so that it happens once.
    Connections { target: Countdown; enabled: root.Screen.name === Qt.application.screens[0].name; function onFinished() { root.act() } }
    MouseArea { anchors.fill: parent; onClicked: root.cancelRequested() }

    Item {
        id: stage       // laid out at normal size and enlarged as a whole
        width: Math.floor(root.width / root.k); height: Math.floor(root.height / root.k)
        scale: root.k; transformOrigin: Item.TopLeft

        Rectangle {
            id: panel
            width: Math.max(420, main.implicitWidth + 32, updates.implicitWidth + 32)
            height: body.y + Math.max(body.height, 20) + 24 + buttons.height + 16
            x: Math.floor((parent.width - width) / 2); y: Math.floor((parent.height - height) / 2)
            border.color: "#000000"
            Face { anchors.fill: parent; anchors.margins: 1; sheen: false }
            MouseArea { anchors.fill: parent }      // a click beside a button must not cancel
            Rectangle { x: 1; y: 1; width: parent.width - 2; height: 1; color: "#ffffff" }
            Rectangle { x: 1; y: 1; width: 1; height: parent.height - 2; color: "#ffffff" }
            Rectangle { x: 1; y: parent.height - 2; width: parent.width - 2; height: 1; color: "#555555" }
            Rectangle { x: parent.width - 2; y: 1; width: 1; height: parent.height - 2; color: "#555555" }

            Image { x: 16; y: 12; width: 48; height: 48; source: "cube.png"; smooth: true; mipmap: true }
            Text {
                x: 80; y: 12; width: parent.width - 96; height: 48; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                text: (root.restarting ? i18nd(root.plasma, "&Restart") : root.halting ? i18nd(root.plasma, "&Shut Down") : i18nd(root.plasma, "&Log Out")).replace("&", "")
                textFormat: Text.PlainText; color: "#000000"; font.family: root.face; font.pixelSize: 18; font.bold: true
            }
            Rectangle { x: 2; y: 68; width: parent.width - 4; height: 1; color: "#555555" }
            Rectangle { x: 2; y: 69; width: parent.width - 4; height: 1; color: "#ffffff" }

            component Line: Text {
                width: parent.width; wrapMode: Text.Wrap; textFormat: Text.PlainText
                color: "#000000"; font.family: root.face; font.pixelSize: 12
            }
            Column {
                id: body
                x: 80; y: 84; width: parent.width - 96; spacing: 8
                Line { text: root.all ? "You are logged in as " + user.loginName + ". What do you want to do?" : root.countdown(); opacity: root.all || Countdown.running ? 1 : 0 }
                Line {
                    visible: sessions.count > 1 && !root.leaving
                    text: i18ndp(root.plasma, "One other user is currently logged in. If the computer is shut down or restarted, that user may lose work.",
                                 "%1 other users are currently logged in. If the computer is shut down or restarted, those users may lose work.", sessions.count - 1)
                }
                Line { visible: rebootToFirmwareSetup; text: i18nd(root.plasma, "When restarted, the computer will enter the firmware setup screen.") }
                Line { visible: rebootToBootLoaderMenu; text: i18nd(root.plasma, "When restarted, the computer will enter the boot loader menu.") }
            }

            // As in OPENSTEP the default button is the rightmost one.
            Column {
                id: buttons
                x: parent.width - 16 - width; y: parent.height - 16 - height; spacing: 8
                Row {
                    id: updates
                    anchors.right: parent.right; spacing: 8
                    visible: softwareUpdatePending && maysd && !root.leaving
                    AlertButton { id: restartUpdate; visible: root.all || root.restarting; text: i18ndc(root.plasma, "@action:button Keep short", "Install Updates and Restart"); onClicked: root.rebootUpdateRequested() }
                    AlertButton { id: haltUpdate; visible: root.all || root.halting; text: i18ndc(root.plasma, "@action:button Keep short", "Install Updates and Shut Down"); onClicked: root.haltUpdateRequested() }
                }
                Row {
                    id: main
                    anchors.right: parent.right; spacing: 8
                    AlertButton { id: cancel; text: i18nd(root.plasma, "&Cancel"); onClicked: root.cancelRequested() }
                    AlertButton { visible: spdMethods.SuspendState && root.all; text: i18ndc(root.plasma, "Suspend to RAM", "Slee&p"); onClicked: root.suspendRequested(2) }
                    AlertButton { visible: spdMethods.HibernateState && root.all; text: i18nd(root.plasma, "&Hibernate"); onClicked: root.suspendRequested(4) }
                    AlertButton { id: logout; visible: canLogout && (root.all || root.leaving); text: root.all ? i18nd(root.plasma, "&Log Out") : i18nd(root.plasma, "&Log Out Now"); onClicked: root.logoutRequested() }
                    AlertButton { id: restart; visible: maysd && (root.all || root.restarting); text: root.all ? i18nd(root.plasma, "&Restart") : i18nd(root.plasma, "&Restart Now"); onClicked: root.rebootRequested() }
                    AlertButton { id: halt; visible: maysd && (root.all || root.halting); text: root.all ? i18nd(root.plasma, "&Shut Down") : i18nd(root.plasma, "&Shut Down Now"); onClicked: root.haltRequested() }
                }
            }
        }
    }
    Component.onCompleted: {
        Countdown.started = !all;
        // Return does what the countdown would do; with every choice on offer, Plasma's default is Shut Down.
        const wanted = leaving ? logout : restarting ? (softwareUpdatePending ? restartUpdate : restart)
                     : halting ? (softwareUpdatePending ? haltUpdate : halt) : halt;
        (wanted.visible ? wanted : logout.visible ? logout : cancel).forceActiveFocus();
    }
}
