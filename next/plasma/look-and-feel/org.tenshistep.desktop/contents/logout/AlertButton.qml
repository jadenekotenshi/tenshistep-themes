import QtQuick
// OPENSTEP push button. Edges and the return arrow are the measured ones in bevel.h and
// glyphs.h. The arrow marks the button that Return presses, so it follows the focus.
Item {
    id: b
    property string text        // with Plasma's "&" before the letter that works with Alt
    readonly property string label: text.replace(/&(.)/, "$1")
    readonly property string letter: (/&(.)/.exec(text) || ["", ""])[1]
    readonly property bool down: area.pressed && area.containsMouse
    signal clicked()
    width: Math.max(80, Math.ceil(caption.implicitWidth) + 48); height: 24
    activeFocusOnTab: true
    function step(forward) { nextItemInFocusChain(forward).forceActiveFocus() }

    Rectangle { anchors.fill: parent; color: b.down ? "#ffffff" : "#aaaaaa" }
    Rectangle { width: parent.width; height: 1; color: b.down ? "#000000" : "#ffffff" }
    Rectangle { width: 1; height: parent.height; color: b.down ? "#000000" : "#ffffff" }
    Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: b.down ? "#ffffff" : "#000000" }
    Rectangle { x: parent.width - 1; width: 1; height: parent.height; color: b.down ? "#ffffff" : "#000000" }
    Rectangle { x: 1; y: parent.height - 2; width: parent.width - 2; height: 1; color: "#555555"; visible: !b.down }
    Rectangle { x: parent.width - 2; y: 1; width: 1; height: parent.height - 2; color: "#555555"; visible: !b.down }
    Text {
        id: caption
        x: Math.floor((parent.width - width) / 2) + (b.down ? 1 : 0); y: Math.floor((parent.height - height) / 2) + (b.down ? 1 : 0)
        text: b.label; textFormat: Text.PlainText; color: "#000000"; font.family: "Nimbus Sans"; font.pixelSize: 12
    }
    Canvas {
        x: parent.width - 20 + (b.down ? 1 : 0); y: 6 + (b.down ? 1 : 0); width: 14; height: 10
        smooth: false; visible: b.activeFocus
        readonly property var rows: ["..........####", "....##....#...", "...#++....#...", "..#+.+#####...", ".#+...........",
                                     "#+............", ".#............", "..#..ooooooooo", "...#.o........", "....#o........"]
        onPaint: {
            const c = getContext("2d"); c.reset();
            for (let y = 0; y < 10; y++) for (let x = 0; x < 14; x++) {
                const p = rows[y][x]; if (p === ".") continue;
                c.fillStyle = p === "#" ? "#000000" : p === "+" ? "#555555" : "#ffffff"; c.fillRect(x, y, 1, 1);
            }
        }
    }
    MouseArea { id: area; anchors.fill: parent; onClicked: b.clicked() }
    Shortcut { enabled: b.visible && b.letter !== ""; sequence: "Alt+" + b.letter; onActivated: b.clicked() }
    Keys.onPressed: e => {
        Countdown.stopped = true;
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { if (!e.isAutoRepeat) b.clicked() }
        else if (e.key === Qt.Key_Left || e.key === Qt.Key_Up) step(false);
        else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) step(true);
        else return;
        e.accepted = true;
    }
    Accessible.role: Accessible.Button
    Accessible.name: b.label
    Accessible.onPressAction: b.clicked()
}
