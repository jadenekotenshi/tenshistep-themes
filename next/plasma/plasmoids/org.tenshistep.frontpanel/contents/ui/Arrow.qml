import QtQuick
// Small stepped triangle, drawn from whole pixels.
Item {
    id: a
    property bool up: true
    property int rows: 4
    property color ink: "#000000"
    width: rows * 2; height: rows
    Repeater {
        model: a.rows
        Rectangle {
            required property int index
            readonly property int n: a.up ? index + 1 : a.rows - index
            x: a.rows - n; y: index; width: 2 * n; height: 1; color: a.ink
        }
    }
}
