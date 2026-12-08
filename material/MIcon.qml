import QtQuick

// Material Symbols Rounded icon, by name: MIcon { text: "wifi" }
Text {
    property real fill: 0
    property int size: 20

    font.family: Theme.iconFont
    font.pixelSize: size
    font.variableAxes: ({ "FILL": fill, "opsz": 24 })
    color: Theme.textColor
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
}
