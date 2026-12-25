import QtQuick
import QtCore
import org.kde.ksvg as KSvg
// A 64 px Dock tile: shaded face, two-pixel white edge, thin dark and black shadow.
Item {
    id: p
    property bool down: false
    readonly property bool metal: KSvg.ImageSet.imageSetName === "TenshiSTEP-Metal"
    width: 64; height: 64
    Rectangle { anchors.fill: parent; color: "#ffffff" }
    Image { x: 2; y: 2; width: 60; height: 60; source: p.metal ? StandardPaths.locate(StandardPaths.GenericDataLocation, "plasma/desktoptheme/TenshiSTEP-Metal/tile.png") : "tile.svg"; visible: !p.down }
    Rectangle { visible: !p.down; x: 2; y: 62; width: 61; height: 1; color: "#26262a" }
    Rectangle { visible: !p.down; x: 62; y: 2; width: 1; height: 61; color: "#26262a" }
    Rectangle { x: 1; y: 63; width: 63; height: 1; color: "#000000" }
    Rectangle { x: 63; width: 1; height: 64; color: "#000000" }
}
