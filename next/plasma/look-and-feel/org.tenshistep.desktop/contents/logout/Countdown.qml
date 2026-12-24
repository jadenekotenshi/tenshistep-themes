pragma Singleton
import QtQuick
// There is one panel per screen; a key pressed on any of them stops the countdown on all.
QtObject { property bool stopped: false }
