import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.SystemTray

PanelWindow {
    id: bar

    required property var modelData
    screen: modelData

    anchors { top: true; left: true; right: true }
    implicitHeight: 48
    color: "transparent"
    WlrLayershell.namespace: "material-bar"

    SystemClock { id: clock; precision: SystemClock.Minutes }

    Item {
        anchors.fill: parent
        anchors.topMargin: 8
        anchors.leftMargin: 10
        anchors.rightMargin: 10

        // ------------------------------------------------------------ left
        RowLayout {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Workspaces { screen: bar.screen }

            // Running apps: opens the Active drop-down (ActiveApps.qml)
            Island {
                id: activeBtn
                readonly property int count: ToplevelManager.toplevels.values.length
                clickable: true
                spacing: 7
                color: Globals.appsOpen ? Theme.primaryContainer
                    : Theme.withAlpha(Theme.surfaceContainer, Theme.barOpacity)
                onClicked: {
                    Globals.appsAnchorX = activeBtn.mapToItem(null, 0, 0).x;
                    Globals.appsOpen = !Globals.appsOpen;
                }

                MIcon { text: "apps"; size: 17; color: Theme.primary }
                MText { text: "Active"; font.weight: Font.Medium }
                Rectangle {
                    visible: activeBtn.count > 0
                    implicitWidth: Math.max(20, activeCount.implicitWidth + 10)
                    implicitHeight: 18
                    radius: 9
                    color: Theme.primary
                    MText {
                        id: activeCount
                        anchors.centerIn: parent
                        text: activeBtn.count
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: Theme.textOnPrimary
                    }
                }
            }
        }

        // ---------------------------------------------------------- centre
        Island {
            anchors.centerIn: parent
            clickable: true
            onClicked: Globals.sidebarOpen = !Globals.sidebarOpen

            MIcon { text: "calendar_month"; size: 16; color: Theme.primary }
            MText { text: Qt.formatDateTime(clock.date, "ddd d MMM"); color: Theme.subtextColor }
            MText {
                text: Qt.formatDateTime(clock.date, Theme.timeFormat)
                font.weight: Font.DemiBold
                color: Theme.primary
            }
        }

        // ----------------------------------------------------------- right
        RowLayout {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            // System tray (nm-applet, Discord, etc.)
            Island {
                visible: SystemTray.items.values.length > 0
                padding: 12
                spacing: 10

                Repeater {
                    model: SystemTray.items
                    delegate: IconImage {
                        id: trayIcon
                        required property var modelData
                        implicitSize: 16
                        source: modelData.icon
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                const item = trayIcon.modelData;
                                if (mouse.button === Qt.LeftButton && !item.onlyMenu) {
                                    item.activate();
                                } else if (item.hasMenu) {
                                    const p = trayIcon.mapToItem(null, 0, trayIcon.height + 10);
                                    item.display(bar, p.x, p.y);
                                }
                            }
                        }
                    }
                }
            }

            // Network / bluetooth / volume / battery -> opens the panel
            // (right-click opens straight to the Wi-Fi page)
            Island {
                clickable: true
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        Globals.sidebarPage = "wifi";
                        Wifi.refresh();
                        Globals.sidebarOpen = true;
                    } else Globals.sidebarOpen = !Globals.sidebarOpen;
                }

                MIcon { text: SysState.netIcon; size: 17 }
                MIcon {
                    visible: SysState.btPowered
                    text: SysState.btConnected > 0 ? "bluetooth_connected" : "bluetooth"
                    size: 17
                }
                RowLayout {
                    spacing: 3
                    MIcon { text: SysState.volumeIcon; size: 17 }
                    MText { text: Math.round(SysState.volume * 100) + "%"; font.pixelSize: 12 }
                }
                RowLayout {
                    visible: SysState.hasBattery
                    spacing: 2
                    MIcon {
                        text: SysState.batteryIcon
                        size: 17
                        rotation: 90
                        fill: 1
                        color: !SysState.charging && SysState.battery < 20 ? Theme.errorColor : Theme.textColor
                    }
                    MText { text: Math.round(SysState.battery) + "%"; font.pixelSize: 12 }
                }

                WheelHandler {
                    onWheel: event => SysState.setVolume(SysState.volume + (event.angleDelta.y > 0 ? 0.05 : -0.05))
                }
            }

            // Notifications bell
            Island {
                clickable: true
                padding: 12
                spacing: 6
                onClicked: Globals.sidebarOpen = !Globals.sidebarOpen

                MIcon {
                    text: Notifs.dnd ? "notifications_off"
                        : Notifs.count > 0 ? "notifications_unread" : "notifications"
                    fill: Notifs.count > 0 ? 1 : 0
                    color: Notifs.count > 0 && !Notifs.dnd ? Theme.primary : Theme.textColor
                    size: 18
                }
                MText {
                    visible: Notifs.count > 0
                    text: Notifs.count
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
