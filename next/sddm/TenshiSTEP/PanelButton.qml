import QtQuick
// 50 px button on the panel; its face is the panel gradient itself.
Item {
    id: b
    property string label
    property string fontFamily
    property alias glyph: art.data
    signal clicked()
    width: 50; height: 50
    activeFocusOnTab: true
    Rectangle { anchors.fill: parent; color: "#ffffff"; opacity: area.pressed ? .6 : 0 }
    Rectangle { width: parent.width; height: 1; color: "#dddddd" }
    Rectangle { width: 1; height: parent.height; color: "#dddddd" }
    Rectangle { x: 1; y: 48; width: 48; height: 1; color: "#444444" }
    Rectangle { x: 48; y: 1; width: 1; height: 48; color: "#444444" }
    Rectangle { y: 49; width: 50; height: 1; color: "#111111" }
    Rectangle { x: 49; width: 1; height: 50; color: "#111111" }
    Item { id: art; x: 11; y: 4; width: 28; height: 28 }
    Text { y: 34; width: 50; horizontalAlignment: Text.AlignHCenter; text: b.label; color: "#000000"; font.family: b.fontFamily; font.pixelSize: 10 }
    Rectangle { anchors.fill: parent; anchors.margins: 3; color: "transparent"; border.color: "#333333"; visible: b.activeFocus }
    MouseArea { id: area; anchors.fill: parent; onClicked: b.clicked() }
    Keys.onReturnPressed: b.clicked()
    Keys.onSpacePressed: b.clicked()
    Accessible.role: Accessible.Button
    Accessible.name: b.label
}
