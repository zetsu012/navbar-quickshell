import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland

// Per-monitor workspace indicator: each bar only shows the workspaces that
// live on its own screen, numbered 1..n for that screen. Matches the
// SUPER + mouse-wheel binding in ~/.config/hypr/UserConfigs/user_keybinds.lua.
Island {
    id: root

    property var screen: null
    readonly property var monitor: screen ? Hyprland.monitorFor(screen) : Hyprland.focusedMonitor
    readonly property string monName: monitor?.name ?? ""

    padding: 6
    spacing: 4

    readonly property int activeId: monitor?.activeWorkspace?.id ?? -1
    readonly property var mine: Hyprland.workspaces.values
        .filter(w => w.id > 0 && w.monitor?.name === root.monName)
        .map(w => w.id)
        .sort((a, b) => a - b)

    function focusMonitorThen(cmdLua, cmdLegacy) {
        if (Hyprland.focusedMonitor?.name !== root.monName)
            Hyprland.dispatch(Hyprland.usingLua
                ? `hl.dsp.focus({ monitor = "${root.monName}" })`
                : `focusmonitor ${root.monName}`);
        Hyprland.dispatch(Hyprland.usingLua ? cmdLua : cmdLegacy);
    }

    function go(id) {
        focusMonitorThen(`hl.dsp.focus({ workspace = ${id} })`, `workspace ${id}`);
    }

    function newWorkspace() {
        const used = Hyprland.workspaces.values.map(w => w.id);
        let id = 1;
        while (used.includes(id)) id++;
        go(id);
    }

    Repeater {
        model: root.mine

        delegate: Rectangle {
            id: ws
            required property int index
            required property int modelData
            readonly property bool active: modelData === root.activeId

            implicitWidth: active ? 38 : 22
            implicitHeight: 22
            radius: 11
            color: active ? Theme.primary
                : wsMa.containsMouse ? Theme.surfaceContainerHighest
                : Theme.withAlpha(Theme.surfaceContainerHighest, 0.6)
            Behavior on implicitWidth { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: Theme.animMs } }

            MText {
                anchors.centerIn: parent
                text: ws.index + 1          // numbered per screen
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: ws.active ? Theme.textOnPrimary : Theme.textColor
            }

            MouseArea {
                id: wsMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.go(ws.modelData)
            }
        }
    }

    // "+" : new workspace on this screen
    Rectangle {
        implicitWidth: 22
        implicitHeight: 22
        radius: 11
        color: addMa.containsMouse ? Theme.withAlpha(Theme.textColor, 0.08) : "transparent"
        MIcon {
            anchors.centerIn: parent
            text: "add"
            size: 14
            color: Theme.subtextColor
        }
        MouseArea {
            id: addMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.newWorkspace()
        }
    }

    // Scrolling moves through this screen's workspaces only. Scrolling past the
    // last one opens a new workspace, but only if the current one has windows.
    function scroll(d) {
        const i = root.mine.indexOf(root.activeId);
        if (d > 0) {
            if (i >= 0 && i < root.mine.length - 1) go(root.mine[i + 1]);
            else if ((root.monitor?.activeWorkspace?.toplevels?.values?.length ?? 0) > 0) newWorkspace();
        } else if (i > 0) {
            go(root.mine[i - 1]);
        }
    }

    WheelHandler {
        onWheel: event => root.scroll(event.angleDelta.y < 0 ? 1 : -1)
    }
}
