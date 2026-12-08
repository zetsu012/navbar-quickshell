import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland

// Drop-down from the bar's "Active" button: running apps grouped by app, each
// window listed with its title and workspace. Click a window to focus it,
// the x to close it, or "Close all" to close every window of that app.
PanelWindow {
    id: win

    screen: Globals.homeScreen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: Globals.appsOpen || hideTimer.running
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "material-apps"
    WlrLayershell.keyboardFocus: Globals.appsOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    Timer { id: hideTimer; interval: 360 }
    Connections {
        target: Globals
        function onAppsOpenChanged() {
            if (Globals.appsOpen) panel.forceActiveFocus();
            else hideTimer.restart();
        }
    }

    // ------------------------------------------------------------------ data
    function hyprFor(t) { return Hyprland.toplevels.values.find(h => h.wayland === t) ?? null; }

    readonly property var groups: {
        void DesktopEntries.applications.values;   // re-run once desktop entries have loaded
        const map = {};
        for (const t of ToplevelManager.toplevels.values) {
            const id = t.appId || "unknown";
            const key = id.toLowerCase();
            if (!map[key]) {
                const entry = DesktopEntries.heuristicLookup(id);
                map[key] = { appId: id, name: entry?.name || id, icon: entry?.icon || id, windows: [] };
            }
            map[key].windows.push(t);
        }
        const list = Object.values(map);
        for (const g of list)
            g.windows.sort((a, b) => (hyprFor(a)?.workspace?.id ?? 0) - (hyprFor(b)?.workspace?.id ?? 0));
        return list.sort((a, b) => a.name.localeCompare(b.name));
    }
    readonly property int windowCount: ToplevelManager.toplevels.values.length

    function focus(t) {
        t.activate();
        Globals.appsOpen = false;
    }

    // Dim + click-outside-to-close.
    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: Globals.appsOpen ? 0.18 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs } }
        MouseArea { anchors.fill: parent; onClicked: Globals.appsOpen = false }
    }

    Item {
        anchors.fill: parent
        anchors.topMargin: 50
        clip: true

        Rectangle {
            id: panel

            width: 420
            height: Math.min(parent.height - 16, col.implicitHeight + 28)
            x: Math.max(10, Math.min(parent.width - width - 10, Globals.appsAnchorX))
            y: Globals.appsOpen ? 6 : -height - 20
            opacity: Globals.appsOpen ? 1 : 0
            Behavior on y { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
            Behavior on opacity { NumberAnimation { duration: 200 } }

            radius: 24
            color: Theme.surface
            border.width: 1
            border.color: Theme.withAlpha(Theme.outline, 0.6)
            focus: true
            Keys.onEscapePressed: Globals.appsOpen = false

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: col
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 4
                    MText { text: "Active"; font.pixelSize: 17; font.weight: Font.DemiBold }
                    MText {
                        text: win.groups.length + (win.groups.length === 1 ? " app · " : " apps · ")
                            + win.windowCount + (win.windowCount === 1 ? " window" : " windows")
                        font.pixelSize: 12
                        color: Theme.subtextColor
                    }
                    Item { Layout.fillWidth: true }
                    IconBtn { icon: "close"; size: 32; onClicked: Globals.appsOpen = false }
                }

                ListView {
                    id: list
                    Layout.fillWidth: true
                    Layout.preferredHeight: win.groups.length === 0 ? 100 : Math.min(contentHeight, 560)
                    clip: true
                    spacing: 8
                    boundsBehavior: Flickable.StopAtBounds
                    model: win.groups

                    MText {
                        anchors.centerIn: parent
                        visible: win.groups.length === 0
                        text: "No open windows"
                        color: Theme.subtextColor
                    }

                    delegate: Rectangle {
                        id: grp
                        required property var modelData
                        width: ListView.view.width
                        implicitHeight: grpCol.implicitHeight + 16
                        radius: 18
                        color: Theme.surfaceContainer

                        ColumnLayout {
                            id: grpCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 8
                            spacing: 2

                            // app header
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.leftMargin: 6
                                spacing: 10
                                Item {
                                    readonly property string path: grp.modelData.icon.startsWith("/")
                                        ? "file://" + grp.modelData.icon : Quickshell.iconPath(grp.modelData.icon, true)
                                    implicitWidth: 24
                                    implicitHeight: 24
                                    IconImage { anchors.fill: parent; visible: parent.path !== ""; source: parent.path }
                                    MIcon { anchors.centerIn: parent; visible: parent.path === ""; text: "apps"; size: 20; color: Theme.primary }
                                }
                                MText {
                                    Layout.fillWidth: true
                                    text: grp.modelData.name
                                    font.weight: Font.DemiBold
                                }
                                Rectangle {
                                    visible: grp.modelData.windows.length > 1
                                    implicitWidth: Math.max(22, cnt.implicitWidth + 12)
                                    implicitHeight: 20
                                    radius: 10
                                    color: Theme.primaryContainer
                                    MText { id: cnt; anchors.centerIn: parent; text: grp.modelData.windows.length; font.pixelSize: 11 }
                                }
                                Rectangle {
                                    visible: grp.modelData.windows.length > 1
                                    implicitWidth: caRow.implicitWidth + 18
                                    implicitHeight: 28
                                    radius: 14
                                    color: caMa.containsMouse ? Theme.withAlpha(Theme.errorColor, 0.22) : Theme.surfaceContainerHigh
                                    RowLayout {
                                        id: caRow
                                        anchors.centerIn: parent
                                        spacing: 4
                                        MIcon { text: "close"; size: 15 }
                                        MText { text: "Close all"; font.pixelSize: 11 }
                                    }
                                    MouseArea {
                                        id: caMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { for (const t of grp.modelData.windows.slice()) t.close(); }
                                    }
                                }
                            }

                            // one row per window
                            Repeater {
                                model: grp.modelData.windows
                                delegate: Rectangle {
                                    id: wrow
                                    required property var modelData
                                    readonly property var hypr: win.hyprFor(modelData)
                                    Layout.fillWidth: true
                                    implicitHeight: 44
                                    radius: 12
                                    color: modelData.activated ? Theme.primaryContainer
                                        : wMa.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                                    MouseArea {
                                        id: wMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: win.focus(wrow.modelData)
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 4
                                        spacing: 10
                                        MIcon {
                                            text: "web_asset"
                                            size: 16
                                            color: wrow.modelData.activated ? Theme.primary : Theme.subtextColor
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0
                                            MText {
                                                Layout.fillWidth: true
                                                text: wrow.modelData.title || grp.modelData.name
                                                font.pixelSize: 12
                                            }
                                            MText {
                                                Layout.fillWidth: true
                                                font.pixelSize: 10
                                                color: Theme.subtextColor
                                                text: [
                                                    wrow.hypr?.workspace ? "Workspace " + wrow.hypr.workspace.name : "",
                                                    wrow.modelData.activated ? "Focused" : "",
                                                    wrow.modelData.minimized ? "Minimized" : "",
                                                    wrow.modelData.fullscreen ? "Fullscreen" : ""
                                                ].filter(s => s !== "").join(" · ")
                                            }
                                        }
                                        IconBtn {
                                            icon: "close"
                                            size: 30
                                            onClicked: wrow.modelData.close()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
