pragma Singleton
import QtQuick
import Quickshell

Singleton {
    property bool sidebarOpen: false
    property string sidebarPage: "main"   // main | wifi
    property bool appsOpen: false           // "Active" apps drop-down
    property real appsAnchorX: 0            // x of the Active button on screen
    onSidebarOpenChanged: if (sidebarOpen) appsOpen = false
    onAppsOpenChanged: if (appsOpen) sidebarOpen = false

    // Built-in laptop screen. Bar, panel and notification popups live only here.
    // Falls back to the first screen if eDP-1 is missing (e.g. lid closed).
    // Override with MATERIAL_SCREEN=HDMI-A-1 (see `hyprctl monitors`) before starting quickshell.
    readonly property string homeScreenName: Quickshell.env("MATERIAL_SCREEN") || "eDP-1"
    readonly property var homeScreen: Quickshell.screens.find(s => s.name === homeScreenName) ?? Quickshell.screens[0]
}
