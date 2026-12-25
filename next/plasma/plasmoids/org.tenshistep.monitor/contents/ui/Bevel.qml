import QtQuick
// NeXT bevel: white top/left, black bottom/right, dark grey inside the shadow.
Rectangle {
    id: b
    property bool down: false
    property bool inset: false
    color: down ? "#ffffff" : "#aaaaaa"
    Rectangle { width: parent.width; height: 1; color: b.inset ? "#555555" : "#ffffff" }
    Rectangle { width: 1; height: parent.height; color: b.inset ? "#555555" : "#ffffff" }
    Rectangle { visible: !b.inset; x: 1; y: parent.height - 2; width: parent.width - 2; height: 1; color: "#555555" }
    Rectangle { visible: !b.inset; x: parent.width - 2; y: 1; width: 1; height: parent.height - 2; color: "#555555" }
    Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: b.inset ? "#ffffff" : "#000000" }
    Rectangle { x: parent.width - 1; width: 1; height: parent.height; color: b.inset ? "#ffffff" : "#000000" }
}
