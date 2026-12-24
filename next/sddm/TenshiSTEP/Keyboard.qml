import QtQuick
// On-screen keyboard. It hands over characters, not key codes, so what is printed on a key
// is what goes into the password whatever keyboard layout is active, on X11 and Wayland alike.
Item {
    id: board
    property string fontFamily
    property bool shift: false
    property bool caps: false
    property bool accents: false
    readonly property bool upper: shift !== caps
    signal typed(string character)
    signal erase()
    signal enter()
    signal touched()
    width: 658; height: 218

    readonly property var plain: ["`1234567890-=", "qwertyuiop[]\\", "asdfghjkl;'", "zxcvbnm,./"]
    readonly property var shifted: ["~!@#$%^&*()_+", "QWERTYUIOP{}|", "ASDFGHJKL:\"", "ZXCVBNM<>?"]
    readonly property var accented: ["àáâãäåæçèéêëì", "íîïðñòóôõöøœß", "ùúûüýÿþ¿¡€£", "«»§°±·¢¥µ×"]
    function face(row, column) {
        if (accents) {
            const c = accented[row][column];
            return upper && /[à-öø-þÿœ]/.test(c) ? c.toUpperCase() : c;
        }
        // Caps Lock turns letters only; Shift turns every key.
        const letter = /[a-z]/.test(plain[row][column]);
        return (letter ? upper : shift) ? shifted[row][column] : plain[row][column];
    }

    component Key: Item {
        id: key
        property string label
        property bool latched: false
        property bool repeats: false
        readonly property bool down: area.pressed || latched
        signal hit()
        width: 42; height: 38
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: hit()
        Rectangle { anchors.fill: parent; color: key.down ? "#ffffff" : "#000000" }
        Rectangle { width: parent.width - 1; height: parent.height - 1; color: key.down ? "#000000" : "#ffffff" }
        Rectangle { x: 1; y: 1; width: parent.width - 2; height: parent.height - 2; color: key.down ? "#ffffff" : "#555555" }
        Rectangle { x: 1; y: 1; width: parent.width - 3; height: parent.height - 3; color: key.down ? "#ffffff" : "#aaaaaa" }
        Text { anchors.centerIn: parent; text: key.label; textFormat: Text.PlainText; color: "#000000"; font.family: board.fontFamily; font.pixelSize: key.label.length > 1 ? 12 : 16 }
        MouseArea { id: area; anchors.fill: parent; onPressed: { board.touched(); key.hit() } }
        Timer { interval: 450; running: key.repeats && area.pressed; repeat: true; onTriggered: { interval = 60; board.touched(); key.hit() } onRunningChanged: if (!running) interval = 450 }
    }
    component Letters: Row {
        id: letters
        required property int row
        spacing: 2
        Repeater {
            model: board.plain[letters.row].length
            Key {
                required property int index
                label: board.face(letters.row, index)
                onHit: { board.typed(label); board.shift = false }
            }
        }
    }

    // A window without a title bar: black outline, raised grey face.
    Rectangle { anchors.fill: parent; color: "#000000" }
    Rectangle { x: 1; y: 1; width: parent.width - 2; height: parent.height - 2; color: "#555555" }
    Rectangle { x: 1; y: 1; width: parent.width - 3; height: parent.height - 3; color: "#ffffff" }
    Rectangle { x: 2; y: 2; width: parent.width - 4; height: parent.height - 4; color: "#aaaaaa" }
    MouseArea { anchors.fill: parent; onPressed: board.touched() }

    Column {
        x: 10; y: 10; spacing: 2
        Row { spacing: 2
            Letters { row: 0 }
            Key { width: 66; label: "Delete"; repeats: true; onHit: board.erase() } }
        Row { spacing: 2
            Key { width: 64; label: board.accents ? "abc" : "àéñ"; onHit: board.accents = !board.accents }
            Letters { row: 1 } }
        Row { spacing: 2
            Key { width: 78; label: "Caps Lock"; latched: board.caps; onHit: board.caps = !board.caps }
            Letters { row: 2 }
            Key { width: 74; label: "Return"; onHit: board.enter() } }
        Row { spacing: 2
            Key { width: 100; label: "Shift"; latched: board.shift; onHit: board.shift = !board.shift }
            Letters { row: 3 }
            Key { width: 96; label: "Shift"; latched: board.shift; onHit: board.shift = !board.shift } }
        Key { x: 130; width: 378; label: " "; Accessible.name: "Space"; onHit: board.typed(" ") }
    }
}
