pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root

    property bool dnd: false
    property var popups: []
    property var times: ({})
    readonly property var all: server.trackedNotifications.values
    readonly property int count: all.length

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
            n.tracked = true;
            root.times[n.id] = Date.now();
            n.closed.connect(() => root.removePopup(n));
            if (!root.dnd || n.urgency === NotificationUrgency.Critical)
                root.popups = [n, ...root.popups.filter(p => p !== n)].slice(0, 4);
        }
    }
}
