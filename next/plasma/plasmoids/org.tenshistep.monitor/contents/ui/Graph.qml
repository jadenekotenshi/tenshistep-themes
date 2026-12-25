import QtQuick
import org.kde.ksysguard.sensors as Sensors
import org.kde.plasma.core as PlasmaCore

// A Dock tile with a scrolling graph of one sensor, or of two stacked: white below, grey on top.
Item {
    id: g
    property string label
    property string first
    property string second
    property real full: 0          // the graph's height in the sensor's units; 0 fits the busiest moment shown
    property string reading: a.formattedValue
    property string tip
    property alias one: a
    property alias two: b
    signal activated()
    width: 64; height: 64

    readonly property int bars: 25
    property var past: []          // [first, second], oldest first
    readonly property real ceiling: full > 0 ? full : Math.max(16384, ...past.map(p => p[0] + p[1]))
    Sensors.Sensor { id: a; sensorId: g.first; enabled: g.visible }
    Sensors.Sensor { id: b; sensorId: g.second; enabled: g.visible && g.second.length > 0 }
    Timer {
        interval: 1000; repeat: true; running: g.visible
        onTriggered: g.past = g.past.concat([[Number(a.value) || 0, Number(b.value) || 0]]).slice(-g.bars)
    }

    Plate {
        down: area.pressed
        Bevel {
            x: 6; y: 5; width: 52; height: 40; inset: true; color: "#000000"
            Item {
                x: 1; y: 1; width: 50; height: 38
                Repeater {
                    model: g.bars
                    Item {
                        id: bar
                        required property int index
                        readonly property var at: g.past[index - g.bars + g.past.length] || [0, 0]
                        readonly property int low: Math.min(38, Math.round(38 * at[0] / g.ceiling))
                        readonly property int high: Math.min(38 - low, Math.round(38 * at[1] / g.ceiling))
                        x: index * 2; width: 2; height: 38
                        Rectangle { y: 38 - bar.low; width: 2; height: bar.low; color: "#ffffff" }
                        Rectangle { y: 38 - bar.low - bar.high; width: 2; height: bar.high; color: "#aaaaaa" }
                    }
                }
            }
        }
        Text { x: 6; y: 47; height: 13; verticalAlignment: Text.AlignVCenter; text: g.label; color: "#000000"; font.pixelSize: 9; font.bold: true }
        Text { x: 28; width: 30; y: 47; height: 13; verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignRight; text: g.reading; color: "#000000"; font.pixelSize: 9 }
        PlasmaCore.ToolTipArea {
            anchors.fill: parent; mainText: g.tip
            MouseArea { id: area; anchors.fill: parent; onClicked: g.activated(); Accessible.role: Accessible.Button; Accessible.name: g.tip; Accessible.onPressAction: g.activated() }
        }
    }
}
