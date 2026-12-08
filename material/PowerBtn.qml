import QtQuick
import Quickshell

// Power action. Destructive ones need a second click within 3 seconds.
IconBtn {
    id: p

    property string command
    property bool confirm: false
    property bool armed: false

    size: 46
    baseColor: Theme.surfaceContainerHigh
    active: armed
    activeColor: Theme.errorColor
    activeIconColor: Theme.textOnError

    onClicked: {
        if (!confirm || armed) {
            armed = false;
            Globals.sidebarOpen = false;
            Quickshell.execDetached(["sh", "-c", command]);
        } else {
            armed = true;
            disarm.restart();
        }
    }

    Timer { id: disarm; interval: 3000; onTriggered: p.armed = false }
}
