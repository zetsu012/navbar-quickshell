import QtQuick
import QtQuick.Layouts

// Single-choice chips: MChips { label: "Method"; options: [{ value: "a", text: "A" }]; value: "a" }
ColumnLayout {
    id: c

    property string label: ""
    property var options: []
    property string value: ""
    signal picked(string value)

    Layout.fillWidth: true
    spacing: 6

    MText {
        visible: c.label !== ""
        text: c.label
        font.pixelSize: 11
        font.weight: Font.Medium
        color: Theme.subtextColor
    }

    Flow {
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: c.options
            delegate: Rectangle {
                id: chip
                required property var modelData
                readonly property bool sel: c.value === modelData.value
                implicitWidth: chipRow.implicitWidth + 22
                implicitHeight: 30
                radius: 10
                color: sel ? Theme.primaryContainer
                    : chipMa.containsMouse ? Theme.surfaceContainerHighest : "transparent"
                border.width: sel ? 0 : 1
                border.color: Theme.withAlpha(Theme.outline, 0.6)
                Behavior on color { ColorAnimation { duration: Theme.animMs } }

                RowLayout {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 4
                    MIcon { visible: chip.sel; text: "check"; size: 15 }
                    MText { text: chip.modelData.text; font.pixelSize: 12 }
                }
                MouseArea {
                    id: chipMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: c.picked(chip.modelData.value)
                }
            }
        }
    }
}
