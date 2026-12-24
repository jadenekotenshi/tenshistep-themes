pragma Singleton
import QtQuick
// There is one panel per screen. They share one countdown, and a key pressed on any stops it.
Item {
    property bool started: false
    property bool stopped: false
    property int remaining: 30
    readonly property bool running: started && !stopped && remaining > 0
    signal finished()
    Timer {
        interval: 1000; repeat: true; running: parent.running
        onTriggered: if (--parent.remaining <= 0) parent.finished()
    }
}
