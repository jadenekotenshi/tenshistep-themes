import QtQuick
import QtQuick.VirtualKeyboard
// Where Qt's own on-screen keyboard is installed, as on a normal Debian, it opens by itself
// over the password unless the window holds a panel for it. This is that panel, never shown;
// ours is Keyboard.qml. Loaded separately, because the module may not be there.
InputPanel { visible: false; active: false }
