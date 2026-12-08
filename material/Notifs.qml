pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root

    property bool dnd: false
    // Only keep notifications that come from real applications. System events
    // sent by scripts (volume/brightness OSDs, layout switches, screenshots,
    // idle messages, theme changers...) are dropped before they are shown.
    property bool appsOnly: true
    // Lowercased app names that always pass / are always dropped.
    property var allowApps: ["code"]   // VS Code sends appName "Code"
    property var blockApps: ["notify-send", "dunstify", "kb_layout", "t2"]
    property var popups: []
    property var times: ({})
    readonly property var all: server.trackedNotifications.values
    readonly property int count: all.length

    function entryFor(n) {
        void DesktopEntries.applications.values;
        if (n.desktopEntry) {
            const e = DesktopEntries.byId(n.desktopEntry) || DesktopEntries.heuristicLookup(n.desktopEntry);
            if (e) return e;
        }
        if (!n.appName) return null;
        const e = DesktopEntries.heuristicLookup(n.appName);
        if (e) return e;
        // lenient match: "Firefox" vs firefox_firefox.desktop (snap),
        // "Google Chrome" vs com.google.Chrome.desktop, Name= field, WM class
        const want = root.norm(n.appName);
        for (const a of DesktopEntries.applications.values) {
            const id = (a.id || "").toLowerCase();
            const keys = [a.name, a.id, a.startupClass, a.icon, id.split(".").pop(),
                          id.split("_")[0], id.split("-")[0], (a.name || "").split(" ")[0]];
            if (keys.some(k => k && root.norm(k) === want)) return a;
        }
        return null;
    }

    function norm(s) { return String(s).toLowerCase().replace(/[^a-z0-9]/g, ""); }

    // true for notifications from an installed application
    function isAppNotification(n) {
        const name = (n.appName || "").trim().toLowerCase();
        if (root.allowApps.includes(name)) return true;
        if (!name || root.blockApps.includes(name)) return false;
        if (n.transient) return false;               // notify-send -e: OSD-style, not meant to be kept
        const h = n.hints || {};
        for (const k of ["x-canonical-private-synchronous", "synchronous",
                         "private-synchronous", "x-dunst-stack-tag", "value"])
            if (h[k] !== undefined) return false;    // progress bars / replace-in-place OSDs
        return root.entryFor(n) !== null;            // scripts have no desktop entry, apps do
    }

    function removePopup(n) { root.popups = root.popups.filter(p => p !== n); }

    function clearAll() {
        const list = root.all.slice();
        for (const n of list) n.dismiss();
        root.popups = [];
    }

    function timeAgo(n, now) {
        const t = root.times[n?.id];
        if (!t) return "";
        const mins = Math.floor((now.getTime() - t) / 60000);
        if (mins < 1) return "now";
        if (mins < 60) return mins + "m";
        const hrs = Math.floor(mins / 60);
        return hrs < 24 ? hrs + "h" : Math.floor(hrs / 24) + "d";
    }

    NotificationServer {
        id: server
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: n => {
            if (root.appsOnly && !root.isAppNotification(n)) return;   // not tracked: dropped
            n.tracked = true;
            root.times[n.id] = Date.now();
            n.closed.connect(() => root.removePopup(n));
            if (!root.dnd || n.urgency === NotificationUrgency.Critical)
                root.popups = [n, ...root.popups.filter(p => p !== n)].slice(0, 4);
        }
    }
}
