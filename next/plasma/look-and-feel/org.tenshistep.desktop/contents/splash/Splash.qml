import QtQuick
Rectangle {
    id: root
    property int stage
    color: "#555577"
    readonly property real k: height >= 2000 ? 2 : 1
    Image {
        anchors.centerIn: parent
        width: 462 * root.k; height: 260 * root.k
        source: "images/panel.png"
        Text {
            x: 0; y: 104 * root.k; width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: "Starting the Workspace"; color: "#000000"; font.family: "Nimbus Sans"; font.pixelSize: 15 * root.k
        }
        Rectangle {
            x: 131 * root.k; y: 136 * root.k; width: 200 * root.k; height: 10 * root.k; color: "#555555"
            Rectangle { x: 1; y: 1; width: (parent.width - 2) * Math.min(root.stage, 6) / 6; height: parent.height - 2; color: "#ffffff" }
        }
    }
}
