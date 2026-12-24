import QtQuick
// The front panel's clock tile at twice the size.
Item {
    id: tile
    property string fontFamily
    property date now: new Date()
    width: 128; height: 128
    Timer { interval: 1000; running: tile.visible; repeat: true; triggeredOnStart: true; onTriggered: tile.now = new Date() }
    Accessible.role: Accessible.StaticText
    Accessible.name: time.text + ", " + Qt.formatDate(now, Qt.locale().dateFormat(Locale.LongFormat))

    Rectangle { anchors.fill: parent; color: "#000000" }
    Rectangle { width: 127; height: 127; color: "#ffffff" }
    Rectangle { x: 2; y: 2; width: 125; height: 125; color: "#26262a" }
    Image { x: 2; y: 2; width: 124; height: 124; sourceSize: Qt.size(124, 124); source: "tile.svg" }

    Rectangle { x: 12; y: 10; width: 104; height: 34; color: "#ffffff" }
    Rectangle { x: 12; y: 10; width: 103; height: 33; color: "#555555" }
    Rectangle { x: 13; y: 11; width: 102; height: 32; color: "#000000"
        Text { id: time; anchors.fill: parent; anchors.margins: 4; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; fontSizeMode: Text.Fit; minimumPixelSize: 10
            text: Qt.formatTime(tile.now, Qt.locale().timeFormat(Locale.ShortFormat)); color: "#7dff7d"; font.family: tile.fontFamily; font.pixelSize: 23; font.bold: true } }

    Rectangle { x: 24; y: 50; width: 80; height: 68; color: "#ffffff"; border.color: "#000000"
        Rectangle { x: 1; y: 1; width: 78; height: 18; color: "#555555"
            Text { anchors.centerIn: parent; text: Qt.formatDate(tile.now, "ddd").toUpperCase(); color: "#ffffff"; font.family: tile.fontFamily; font.pixelSize: 14; font.bold: true } }
        Text { y: 17; width: 80; horizontalAlignment: Text.AlignHCenter; text: tile.now.getDate(); color: "#000000"; font.family: tile.fontFamily; font.pixelSize: 31; font.bold: true }
        Text { y: 49; width: 80; horizontalAlignment: Text.AlignHCenter; text: Qt.formatDate(tile.now, "MMM").toUpperCase(); color: "#000000"; font.family: tile.fontFamily; font.pixelSize: 13 }
    }
}
