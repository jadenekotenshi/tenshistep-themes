import QtQuick
// Brushed steel in place of the grey. Each face starts somewhere else in the grain.
Item {
    id: f
    property bool lit: false
    property bool sheen: true
    clip: true
    Image {
        x: -Math.floor(Math.random() * 200); y: -Math.floor(Math.random() * 100); width: f.width + 200; height: f.height + 100
        fillMode: Image.Tile; horizontalAlignment: Image.AlignLeft; verticalAlignment: Image.AlignTop
        source: f.lit ? "steel-light.png" : "steel.png"
    }
    Rectangle { anchors.fill: parent; visible: f.sheen && !f.lit; gradient: Gradient { GradientStop { position: 0; color: "#2effffff" } GradientStop { position: 1; color: "#1a000000" } } }
}
