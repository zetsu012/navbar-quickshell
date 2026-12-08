pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

Singleton {
    id: root

    function run(cmd) { Quickshell.execDetached(["sh", "-c", cmd]); }

    // ---------------------------------------------------------------- audio
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property string volumeIcon: (muted || volume <= 0.001) ? "volume_off"
        : volume < 0.34 ? "volume_mute" : volume < 0.67 ? "volume_down" : "volume_up"

    function setVolume(v) {
        if (!sink?.audio) return;
        sink.audio.muted = false;
        sink.audio.volume = Math.max(0, Math.min(1, v));
    }
    function toggleMute() { if (sink?.audio) sink.audio.muted = !sink.audio.muted; }

    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    // -------------------------------------------------------------- battery
    readonly property var bat: UPower.displayDevice
    readonly property bool hasBattery: bat?.isLaptopBattery ?? false
    readonly property real battery: {
        const p = bat?.percentage ?? 0;
        return p <= 1 ? p * 100 : p;
    }
    readonly property bool charging: !UPower.onBattery
    readonly property string batteryIcon: charging ? "battery_charging_full"
        : battery >= 95 ? "battery_full"
        : "battery_" + Math.max(0, Math.min(6, Math.round(battery / 100 * 6))) + "_bar"

    // -------------------------------------------------------------- network
    property string netType: "none"     // wifi | ethernet | none
    property string ssid: ""
    property int signal: 0
    property bool wifiEnabled: true
    readonly property string netIcon: netType === "ethernet" ? "lan"
        : netType === "wifi" ? (signal >= 75 ? "signal_wifi_4_bar" : signal >= 50 ? "network_wifi_3_bar"
                               : signal >= 25 ? "network_wifi_2_bar" : "network_wifi_1_bar")
        : wifiEnabled ? "signal_wifi_0_bar" : "signal_wifi_off"

    function toggleWifi() {
        wifiEnabled = !wifiEnabled;
        run("nmcli radio wifi " + (wifiEnabled ? "on" : "off"));
    }

    Process {
        id: netProc
        command: ["sh", "-c",
            "nmcli radio wifi 2>/dev/null; "
            + "w=$(nmcli -t -f ACTIVE,SSID,SIGNAL dev wifi list --rescan no 2>/dev/null | grep '^yes:' | head -1); "
            + "if [ -n \"$w\" ]; then echo \"WIFI:${w#yes:}\"; "
            + "elif nmcli -t -f TYPE,STATE dev 2>/dev/null | grep -q '^ethernet:connected'; then echo ETH; "
            + "else echo NONE; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n");
                root.wifiEnabled = l[0] === "enabled";
                const s = l[1] ?? "NONE";
                if (s.startsWith("WIFI:")) {
                    const rest = s.slice(5);
                    const i = rest.lastIndexOf(":");
                    root.netType = "wifi";
                    root.ssid = rest.slice(0, i).replace(/\\:/g, ":");
                    root.signal = parseInt(rest.slice(i + 1)) || 0;
                } else {
                    root.netType = s === "ETH" ? "ethernet" : "none";
                    root.ssid = "";
                }
            }
        }
    }

    // ------------------------------------------------------------ bluetooth
    property bool btPowered: false
    property int btConnected: 0

    function toggleBluetooth() {
        btPowered = !btPowered;
        run("bluetoothctl power " + (btPowered ? "on" : "off"));
    }

    Process {
        id: btProc
        command: ["sh", "-c",
            "bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' && echo on || echo off; "
            + "bluetoothctl devices Connected 2>/dev/null | grep -c '^Device'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n");
                root.btPowered = l[0] === "on";
                root.btConnected = parseInt(l[1]) || 0;
            }
        }
    }

    // ----------------------------------------------------------- brightness
    property real brightness: 0.5
    property bool hasBrightness: false
    property double lastBrightnessSet: 0

    function setBrightness(v) {
        brightness = Math.max(0.01, Math.min(1, v));
        lastBrightnessSet = Date.now();
        briApply.restart();
    }

    Timer {
        id: briApply
        interval: 60
        onTriggered: root.run("brightnessctl -q set " + Math.round(root.brightness * 100) + "%")
    }

    Process {
        id: briProc
        command: ["sh", "-c", "brightnessctl -m -c backlight 2>/dev/null | head -1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",");
                if (f.length >= 5 && parseInt(f[4]) > 0) {
                    root.hasBrightness = true;
                    root.brightness = parseInt(f[2]) / parseInt(f[4]);
                }
            }
        }
    }

    // ---------------------------------------------------------- night light
    property bool nightLight: false

    function toggleNightLight() {
        nightLight = !nightLight;
        // KoolDots/JaKooLit setups ship a toggle script; otherwise drive hyprsunset directly.
        run("s=\"$HOME/.config/hypr/scripts/Hyprsunset.sh\"; "
            + "if [ -x \"$s\" ]; then \"$s\" toggle; "
            + "elif pgrep -x hyprsunset >/dev/null; then pkill -x hyprsunset; "
            + "else setsid hyprsunset -t ${MATERIAL_NIGHT_TEMP:-4500} >/dev/null 2>&1 & fi");
    }

    Process {
        id: nlProc
        command: ["sh", "-c", "pgrep -x hyprsunset >/dev/null && echo on || echo off"]
        stdout: StdioCollector { onStreamFinished: root.nightLight = text.trim() === "on" }
    }

    // ---------------------------------------------------------------- logout
    // Uses your own logout script / wlogout when present, else ends the session.
    readonly property string logoutCommand:
        "s=\"$HOME/.config/hypr/scripts/Logout.sh\"; "
        + "if [ -x \"$s\" ]; then \"$s\"; "
        + "elif command -v wlogout >/dev/null; then wlogout; "
        + "else loginctl terminate-session \"$XDG_SESSION_ID\" 2>/dev/null || hyprctl dispatch exit; fi"

    // ------------------------------------------------- optional tools present
    property bool hasNwgLook: false
    Process {
        running: true
        command: ["sh", "-c", "command -v nwg-look >/dev/null && echo yes || echo no"]
        stdout: StdioCollector { onStreamFinished: root.hasNwgLook = text.trim() === "yes" }
    }

    // --------------------------------------------------------------- polling
    function refresh() {
        netProc.running = true;
        btProc.running = true;
        nlProc.running = true;
        if (Date.now() - lastBrightnessSet > 3000) briProc.running = true;
    }

    Timer {
        interval: 4000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
