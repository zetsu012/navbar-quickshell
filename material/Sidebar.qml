import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris

// Slide-out panel: quick settings, sliders, media, notification centre, power.
PanelWindow {
    id: win

    screen: Globals.homeScreen    // built-in screen only
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: Globals.sidebarOpen || hideTimer.running
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "material-sidebar"
    WlrLayershell.keyboardFocus: Globals.sidebarOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    SystemClock { id: clock; precision: SystemClock.Minutes }

    Timer { id: hideTimer; interval: 360 }

    Binding {
        target: Wifi
        property: "watching"
        value: Globals.sidebarOpen && Globals.sidebarPage === "wifi"
    }
    Connections {
        target: Globals
        function onSidebarOpenChanged() {
            if (Globals.sidebarOpen) { SysState.refresh(); panel.forceActiveFocus(); }
            else {
                hideTimer.restart();
                if (!Wifi.picking) Globals.sidebarPage = "main";   // keep the form while a file chooser is open
            }
        }
    }

    // Dim the rest of the screen; click it to close.
    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: Globals.sidebarOpen ? 0.25 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs } }
        MouseArea { anchors.fill: parent; onClicked: Globals.sidebarOpen = false }
    }

    // Clips the panel so it drops down from just under the bar.
    Item {
        anchors.fill: parent
        anchors.topMargin: 50
        clip: true

    Rectangle {
        id: panel

        width: 440
        readonly property bool onWifi: Globals.sidebarPage === "wifi"
        height: Math.min(parent.height - 16, (onWifi ? wifiPage.implicitHeight : content.implicitHeight) + 36)
        x: Math.round((parent.width - width) / 2)    // centred under the clock
        y: Globals.sidebarOpen ? 6 : -height - 20
        opacity: Globals.sidebarOpen ? 1 : 0
        Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: 220 } }

        radius: 28
        color: Theme.surface
        border.width: 1
        border.color: Theme.withAlpha(Theme.outline, 0.6)
        focus: true
        Keys.onEscapePressed: {
            if (onWifi) { if (!wifiPage.handleEscape()) Globals.sidebarPage = "main"; }
            else Globals.sidebarOpen = false;
        }

        MouseArea { anchors.fill: parent }   // keep clicks inside the panel

        WifiPage {
            id: wifiPage
            visible: panel.onWifi
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 18
            maxHeight: panel.parent.height - 16 - 36
            onBack: { Globals.sidebarPage = "main"; panel.forceActiveFocus(); }
        }

        ColumnLayout {
            id: content
            visible: !panel.onWifi
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 18
            spacing: 14

            // ------------------------------------------------------ header
            RowLayout {
                Layout.fillWidth: true
                ColumnLayout {
                    spacing: 0
                    MText {
                        text: Qt.formatDateTime(clock.date, Theme.timeFormat)
                        font.pixelSize: 36
                        font.weight: Font.Medium
                        color: Theme.primary
                    }
                    MText {
                        text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
                        color: Theme.subtextColor
                    }
                }
                Item { Layout.fillWidth: true }
                IconBtn {
                    visible: SysState.hasNwgLook
                    icon: "palette"
                    size: 38
                    baseColor: Theme.surfaceContainerHigh
                    onClicked: { Globals.sidebarOpen = false; SysState.run("nwg-look"); }
                }
                IconBtn {
                    icon: "close"
                    size: 38
                    baseColor: Theme.surfaceContainerHigh
                    onClicked: Globals.sidebarOpen = false
                }
            }

            // ----------------------------------------------- quick tiles
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: 10
                columnSpacing: 10

                QuickTile {
                    icon: SysState.netIcon
                    label: "Wi-Fi"
                    sub: SysState.netType === "wifi" ? SysState.ssid
                        : SysState.netType === "ethernet" ? "Ethernet"
                        : SysState.wifiEnabled ? "Not connected" : "Off"
                    on: SysState.wifiEnabled
                    expandable: true
                    onClicked: SysState.toggleWifi()
                    onExpand: { Globals.sidebarPage = "wifi"; Wifi.refresh(); }
                }
                QuickTile {
                    icon: !SysState.btPowered ? "bluetooth_disabled"
                        : SysState.btConnected > 0 ? "bluetooth_connected" : "bluetooth"
                    label: "Bluetooth"
                    sub: !SysState.btPowered ? "Off"
                        : SysState.btConnected > 0 ? SysState.btConnected + " connected" : "On"
                    on: SysState.btPowered
                    onClicked: SysState.toggleBluetooth()
                }
                QuickTile {
                    icon: Notifs.dnd ? "do_not_disturb_on" : "do_not_disturb_off"
                    label: "Do not disturb"
                    sub: Notifs.dnd ? "On" : "Off"
                    on: Notifs.dnd
                    onClicked: Notifs.dnd = !Notifs.dnd
                }
                QuickTile {
                    icon: "nightlight"
                    label: "Night light"
                    sub: SysState.nightLight ? "On" : "Off"
                    on: SysState.nightLight
                    onClicked: SysState.toggleNightLight()
                }
            }

            // ---------------------------------------------------- sliders
            MSlider {
                icon: SysState.volumeIcon
                value: SysState.muted ? 0 : SysState.volume
                onMoved: v => SysState.setVolume(v)
                onIconClicked: SysState.toggleMute()
            }
            MSlider {
                visible: SysState.hasBrightness
                icon: "light_mode"
                value: SysState.brightness
                onMoved: v => SysState.setBrightness(v)
            }

            // ------------------------------------------------------ media
            Rectangle {
                id: media
                readonly property var player: {
                    const ps = Mpris.players.values;
                    return ps.find(p => p.isPlaying) ?? ps[0] ?? null;
                }
                visible: player !== null
                Layout.fillWidth: true
                implicitHeight: 78
                radius: 24
                color: Theme.surfaceContainer

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 12

                    Rectangle {
                        implicitWidth: 54
                        implicitHeight: 54
                        radius: 16
                        clip: true
                        color: Theme.primaryContainer
                        Image {
                            id: art
                            anchors.fill: parent
                            source: media.player?.trackArtUrl ?? ""
                            fillMode: Image.PreserveAspectCrop
                            visible: status === Image.Ready
                            asynchronous: true
                        }
                        MIcon { anchors.centerIn: parent; visible: !art.visible; text: "music_note"; fill: 1 }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        MText {
                            Layout.fillWidth: true
                            text: media.player?.trackTitle || "Nothing playing"
                            font.weight: Font.DemiBold
                        }
                        MText {
                            Layout.fillWidth: true
                            text: media.player?.trackArtist || media.player?.identity || ""
                            font.pixelSize: 12
                            color: Theme.subtextColor
                        }
                    }
                    IconBtn { icon: "skip_previous"; onClicked: media.player?.previous() }
                    IconBtn {
                        icon: media.player?.isPlaying ? "pause" : "play_arrow"
                        size: 40
                        active: true
                        onClicked: media.player?.togglePlaying()
                    }
                    IconBtn { icon: "skip_next"; onClicked: media.player?.next() }
                }
            }

            // ---------------------------------------------- notifications
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                MText { text: "Notifications"; font.pixelSize: 15; font.weight: Font.DemiBold }
                Rectangle {
                    visible: Notifs.count > 0
                    implicitWidth: Math.max(22, countText.implicitWidth + 12)
                    implicitHeight: 20
                    radius: 10
                    color: Theme.primaryContainer
                    MText { id: countText; anchors.centerIn: parent; text: Notifs.count; font.pixelSize: 11 }
                }
                Item { Layout.fillWidth: true }
                // apps only: hide system events (volume, brightness, screenshots, ...)
                Rectangle {
                    implicitWidth: filterRow.implicitWidth + 22
                    implicitHeight: 32
                    radius: 16
                    color: Notifs.appsOnly ? Theme.primaryContainer
                        : filterMa.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                    RowLayout {
                        id: filterRow
                        anchors.centerIn: parent
                        spacing: 4
                        MIcon { text: Notifs.appsOnly ? "filter_alt" : "filter_alt_off"; size: 16 }
                        MText { text: Notifs.appsOnly ? "Apps only" : "All"; font.pixelSize: 12 }
                    }
                    MouseArea {
                        id: filterMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Notifs.appsOnly = !Notifs.appsOnly
                    }
                }
                Rectangle {
                    visible: Notifs.count > 0
                    implicitWidth: clearRow.implicitWidth + 22
                    implicitHeight: 32
                    radius: 16
                    color: clearMa.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                    RowLayout {
                        id: clearRow
                        anchors.centerIn: parent
                        spacing: 4
                        MIcon { text: "clear_all"; size: 16 }
                        MText { text: "Clear all"; font.pixelSize: 12 }
                    }
                    MouseArea {
                        id: clearMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Notifs.clearAll()
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                // grows with notifications, then scrolls
                Layout.preferredHeight: Notifs.count === 0 ? 110 : Math.min(list.contentHeight, 380)

                ListView {
                    id: list
                    anchors.fill: parent
                    clip: true
                    spacing: 8
                    boundsBehavior: Flickable.StopAtBounds
                    model: ScriptModel { values: [...Notifs.all].reverse() }
    
                    delegate: NotificationCard {
                        required property var modelData
                        notif: modelData
                        now: clock.date
                        width: ListView.view.width
                    }
    
                    add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 200 } }
                    displaced: Transition { NumberAnimation { properties: "y"; duration: 200; easing.type: Easing.OutCubic } }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    visible: Notifs.count === 0
                    spacing: 6
                    MIcon {
                        Layout.alignment: Qt.AlignHCenter
                        text: "notifications_paused"
                        size: 42
                        color: Theme.outline
                    }
                    MText {
                        Layout.alignment: Qt.AlignHCenter
                        text: "You're all caught up"
                        color: Theme.subtextColor
                    }
                }
            }

            // ------------------------------------------------------ power
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 10
                PowerBtn { icon: "lock"; command: "loginctl lock-session" }
                PowerBtn { icon: "bedtime"; command: "systemctl suspend" }
                PowerBtn { icon: "logout"; confirm: true; command: SysState.logoutCommand }
                PowerBtn { icon: "restart_alt"; confirm: true; command: "systemctl reboot" }
                PowerBtn { icon: "power_settings_new"; confirm: true; command: "systemctl poweroff" }
            }
        }
    }
    }
}
