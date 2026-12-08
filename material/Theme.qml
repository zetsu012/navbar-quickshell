pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Colours come from the wallpaper itself: palette.py (next to this file)
// writes ~/.cache/material-theme/palette.json; run it from your wallpaper
// script (see README). The file is watched, so the bar recolours instantly.
// Its text colours are contrast-checked, so they stay readable on any
// wallpaper. Without the file, the dark fallbacks below are used.
Singleton {
    id: root

    // Fallbacks (dark) used until palette.json has been generated.
    property bool dark: true
    property color primary: "#d0bcff"
    property color textOnPrimary: "#381e72"
    property color primaryContainer: "#4f378b"
    property color surface: "#141218"
    property color surfaceContainer: "#211f26"
    property color surfaceContainerHigh: "#2b2930"
    property color surfaceContainerHighest: "#36343b"
    property color textColor: "#e6e0e9"
    property color subtextColor: "#cac4d0"
    property color outline: "#938f99"
    property color errorColor: "#ffb4ab"
    property color textOnError: "#690005"

    readonly property real barOpacity: 0.88
    readonly property string font: "Rubik"
    readonly property string iconFont: "Material Symbols Rounded"
    readonly property string timeFormat: "hh:mm AP"   // use "HH:mm" for 24h
    readonly property int animMs: 220

    function withAlpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }

    function applyPalette(txt) {
        let p;
        try { p = JSON.parse(txt); } catch (e) { return; }
        const keys = ["primary", "textOnPrimary", "primaryContainer", "surface",
            "surfaceContainer", "surfaceContainerHigh", "surfaceContainerHighest",
            "textColor", "subtextColor", "outline", "errorColor", "textOnError"];
        for (const k of keys)
            if (typeof p[k] === "string") root[k] = "#" + p[k].slice(7, 9) + p[k].slice(1, 7); // #rrggbbaa -> #aarrggbb
        if (typeof p.dark === "boolean") root.dark = p.dark;
    }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/material-theme/palette.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.applyPalette(text())
    }
}
