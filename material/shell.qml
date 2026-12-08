//@ pragma UseQApplication
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic

// Material shell for Hyprland: top bar, notification popups, slide-out panel.
// Run with:  qs -c material
// Toggle the panel:  qs -c material ipc call sidebar toggle
// Wi-Fi page:        qs -c material ipc call wifi open

import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    Variants {
        // bar only on the built-in screen (see Globals.homeScreen)
        model: Quickshell.screens.filter(s => s === Globals.homeScreen)
        Bar {}
    }

    NotificationPopups {}
    Sidebar {}
    ActiveApps {}

    IpcHandler {
        target: "sidebar"
        function toggle(): void { Globals.sidebarOpen = !Globals.sidebarOpen; }
        function open(): void { Globals.sidebarOpen = true; }
        function close(): void { Globals.sidebarOpen = false; }
    }

    IpcHandler {
        target: "apps"
        function toggle(): void { Globals.appsOpen = !Globals.appsOpen; }
    }

    IpcHandler {
        target: "wifi"
        function open(): void { Globals.sidebarPage = "wifi"; Globals.sidebarOpen = true; Wifi.refresh(); }
    }

    IpcHandler {
        target: "notifs"
        function clear(): void { Notifs.clearAll(); }
        function toggleDnd(): void { Notifs.dnd = !Notifs.dnd; }
    }
}
