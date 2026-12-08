pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Wi-Fi networks and connections, through wifi.py (which wraps nmcli).
Singleton {
    id: root

    readonly property string helper: Quickshell.shellPath("wifi.py")

    property bool enabled: true
    property string device: ""
    property var networks: []
    property bool scanning: false

    property string busySsid: ""      // network we are connecting to
    property string error: ""
    property string errorSsid: ""

    // Set while a file chooser is open (the panel hides so the dialog is visible).
    property bool picking: false

    signal connectFailed(string ssid, string error)
    signal connected(string ssid)

    function refresh() { if (!listProc.running) listProc.running = true; }

    function rescan() {
        scanning = true;
        scanProc.running = true;
    }

    function setEnabled(on) {
        enabled = on;
        actionProc.exec(["python3", helper, "radio", on ? "on" : "off"]);
    }

    // req: { ssid, kind, password, ... } for a new profile, or { ssid, uuid } for a saved one.
    function connect(req) {
        if (connectProc.running) return;
        error = "";
        errorSsid = "";
        busySsid = req.ssid ?? "";
        connectProc.request = JSON.stringify(req) + "\n";
        connectProc.running = true;
    }

    function forget(uuid) { actionProc.exec(["python3", helper, "forget", uuid]); }
    function disconnect() { actionProc.exec(["python3", helper, "disconnect"]); }

    function kindLabel(kind) {
        return ({
            none: "Open", owe: "Enhanced Open", wep: "WEP", psk: "WPA/WPA2 Personal",
            sae: "WPA3 Personal", leap: "LEAP", dynwep: "Dynamic WEP (802.1X)",
            eap: "Enterprise (802.1X)", eap192: "WPA3 Enterprise 192-bit"
        })[kind] ?? kind;
    }
    function needsCredentials(kind) { return kind !== "none" && kind !== "owe"; }
    function signalIcon(s) {
        return s >= 75 ? "signal_wifi_4_bar" : s >= 50 ? "network_wifi_3_bar"
            : s >= 25 ? "network_wifi_2_bar" : "network_wifi_1_bar";
    }

    // ------------------------------------------------------------ file picker
    property var pickCallback: null
    function pickFile(title, callback) {
        if (pickProc.running) return;
        pickCallback = callback;
        picking = true;
        Globals.sidebarOpen = false;
        pickProc.command = ["zenity", "--file-selection", "--title=" + title,
            "--file-filter=Certificates and keys | *.pem *.crt *.cer *.der *.key *.p12 *.pfx *.pac",
            "--file-filter=All files | *"];
        pickProc.running = true;
    }

    Process {
        id: pickProc
        stdout: StdioCollector { id: pickOut }
        onExited: code => {
            const path = pickOut.text.trim();
            if (code === 0 && path !== "" && root.pickCallback) root.pickCallback(path);
            root.pickCallback = null;
            Globals.sidebarOpen = true;
            root.picking = false;
        }
    }

    // -------------------------------------------------------------- processes
    Process {
        id: listProc
        command: ["python3", root.helper, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                let d;
                try { d = JSON.parse(text); } catch (e) { return; }
                root.enabled = d.enabled;
                root.device = d.device;
                root.networks = d.networks;
            }
        }
    }

    Process {
        id: scanProc
        command: ["python3", root.helper, "rescan"]
        onExited: { scanDone.restart(); }
    }
    // NetworkManager fills in results a few seconds after a rescan request.
    Timer { id: scanDone; interval: 3500; onTriggered: { root.scanning = false; root.refresh(); } }

    Process {
        id: connectProc
        property string request: ""
        command: ["python3", root.helper, "connect"]
        stdinEnabled: true
        onStarted: { write(request); request = ""; }
        stdout: StdioCollector {
            onStreamFinished: {
                const ssid = root.busySsid;
                let r;
                try { r = JSON.parse(text); } catch (e) { r = { ok: false, error: "Helper failed" }; }
                root.busySsid = "";
                if (r.ok) {
                    root.connected(ssid);
                } else {
                    root.error = r.error;
                    root.errorSsid = ssid;
                    root.connectFailed(ssid, r.error);
                }
                root.refresh();
                SysState.refresh();
            }
        }
    }

    Process {
        id: actionProc
        function exec(cmd) { command = cmd; running = true; }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    if (!r.ok) { root.error = r.error; root.errorSsid = ""; }
                } catch (e) {}
                root.refresh();
                SysState.refresh();
            }
        }
    }

    // Poll while the Wi-Fi page is open.
    property bool watching: false
    Timer {
        interval: 5000
        running: root.watching
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
