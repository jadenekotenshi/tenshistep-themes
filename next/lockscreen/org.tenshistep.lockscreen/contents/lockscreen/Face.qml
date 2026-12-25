import QtQuick
// What keys, buttons and panels are made of. TenshiSTEP Metal has its own Face.qml in place of this one.
Rectangle {
    property bool lit: false        // pressed
    property bool sheen: true       // metal buttons catch the light, whole panels do not
    color: lit ? "#ffffff" : "#aaaaaa"
}
