import QtQuick
import QtCore
import org.kde.ksvg as KSvg
// NeXT bevel: white top/left, black bottom/right, dark grey inside the shadow.
Rectangle {
    id: b
    property bool down: false
    property bool inset: false
    // Under TenshiSTEP Metal, brushed steel from that Plasma style; not on displays.
    readonly property bool metal: KSvg.ImageSet.imageSetName === "TenshiSTEP-Metal" && !inset
    color: down ? "#ffffff" : "#aaaaaa"
    Item {
        anchors.fill: parent; clip: true; visible: b.metal
        Image {     // each starts at another place in the grain
            x: -Math.abs(b.x * 3 + b.y) % 200; y: -Math.abs(b.y + b.x) % 100; width: b.width + 200; height: b.height + 100
            fillMode: Image.Tile; horizontalAlignment: Image.AlignLeft; verticalAlignment: Image.AlignTop
            source: b.metal ? StandardPaths.locate(StandardPaths.GenericDataLocation, "plasma/desktoptheme/TenshiSTEP-Metal/steel" + (b.down ? "-light" : "") + ".png") : ""
        }
        Rectangle { anchors.fill: parent; visible: !b.down; gradient: Gradient { GradientStop { position: 0; color: "#2effffff" } GradientStop { position: 1; color: "#1a000000" } } }
    }
    Rectangle { width: parent.width; height: 1; color: b.inset ? "#555555" : "#ffffff" }
    Rectangle { width: 1; height: parent.height; color: b.inset ? "#555555" : "#ffffff" }
    Rectangle { visible: !b.inset; x: 1; y: parent.height - 2; width: parent.width - 2; height: 1; color: "#555555" }
    Rectangle { visible: !b.inset; x: parent.width - 2; y: 1; width: 1; height: parent.height - 2; color: "#555555" }
    Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: b.inset ? "#ffffff" : "#000000" }
    Rectangle { x: parent.width - 1; width: 1; height: parent.height; color: b.inset ? "#ffffff" : "#000000" }
}
