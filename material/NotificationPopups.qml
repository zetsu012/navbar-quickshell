import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: win

    screen: Globals.homeScreen    // built-in screen only
    anchors { top: true; right: true }
    margins { top: 8; right: 10 }
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    implicitWidth: 390
    implicitHeight: Math.max(1, col.implicitHeight)
    visible: Notifs.popups.length > 0 && !Globals.sidebarOpen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "material-notifications"

    Column {
        id: col
        width: parent.width
        spacing: 10

        Repeater {
            model: ScriptModel { values: Notifs.popups }
            delegate: NotificationCard {
                required property var modelData
                notif: modelData
                popup: true
                width: col.width
                onTimedOut: Notifs.removePopup(modelData)
            }
        }
    }
}
