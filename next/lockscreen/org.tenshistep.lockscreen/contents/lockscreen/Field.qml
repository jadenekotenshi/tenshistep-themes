import QtQuick
FocusScope {
    id: f
    property alias text: input.text
    property alias echoMode: input.echoMode
    property alias readOnly: input.readOnly
    property string fontFamily
    signal accepted()
    // For the on-screen keyboard: as if typed at the cursor.
    function insert(t) { if (input.selectionStart !== input.selectionEnd) input.remove(input.selectionStart, input.selectionEnd); input.insert(input.cursorPosition, t) }
    function erase() {
        if (input.selectionStart !== input.selectionEnd) input.remove(input.selectionStart, input.selectionEnd);
        else if (input.cursorPosition > 0) input.remove(input.cursorPosition - 1, input.cursorPosition);
    }
    width: 328; height: 30
    Rectangle { anchors.fill: parent; color: "#ffffff" }
    Rectangle { x: 1; y: 1; width: parent.width - 2; height: parent.height - 2; color: "#a9a9a9" }
    Rectangle { x: 0; y: 0; width: parent.width - 1; height: 2; color: "#262626" }
    Rectangle { x: 0; y: 0; width: 2; height: parent.height - 1; color: "#262626" }
    Rectangle { x: 2; y: 2; width: parent.width - 4; height: parent.height - 4; color: "#ffffff" }
    TextInput {
        id: input
        anchors.fill: parent; anchors.margins: 5
        focus: true; clip: true; color: "#000000"; selectionColor: "#aaaaaa"; selectedTextColor: "#000000"
        verticalAlignment: TextInput.AlignVCenter
        font.family: f.fontFamily; font.pixelSize: 17
        onAccepted: f.accepted()
    }
}
