import QtQuick
import QtQuick.Layouts

// Outlined text field: MField { label: "Password"; secret: true }
// browse: true adds a folder button that opens a file chooser.
ColumnLayout {
    id: f

    property string label: ""
    property string placeholder: ""
    property alias text: input.text
    property bool secret: false
    property bool browse: false
    property string hint: ""
    property bool invalid: false
    readonly property alias inputItem: input
    signal accepted

    Layout.fillWidth: true
    spacing: 4

    MText {
        visible: f.label !== ""
        text: f.label
        font.pixelSize: 11
        font.weight: Font.Medium
        color: input.activeFocus ? Theme.primary : Theme.subtextColor
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 40
        radius: 12
        color: Theme.surfaceContainerHigh
        border.width: input.activeFocus || f.invalid ? 2 : 1
        border.color: f.invalid ? Theme.errorColor
            : input.activeFocus ? Theme.primary : Theme.withAlpha(Theme.outline, 0.5)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 4
            spacing: 2

            TextInput {
                id: input
                property bool reveal: false
                Layout.fillWidth: true
                clip: true
                color: Theme.textColor
                selectionColor: Theme.primary
                selectedTextColor: Theme.textOnPrimary
                font.family: Theme.font
                font.pixelSize: 13
                echoMode: f.secret && !reveal ? TextInput.Password : TextInput.Normal
                selectByMouse: true
                onAccepted: f.accepted()

                MText {
                    anchors.fill: parent
                    visible: input.text === "" && !input.activeFocus
                    text: f.placeholder
                    color: Theme.withAlpha(Theme.subtextColor, 0.6)
                }
            }
            IconBtn {
                visible: f.secret
                icon: input.reveal ? "visibility_off" : "visibility"
                size: 32
                onClicked: input.reveal = !input.reveal
            }
            IconBtn {
                visible: f.browse
                icon: "folder_open"
                size: 32
                onClicked: Wifi.pickFile(f.label || "Choose a file", p => input.text = p)
            }
        }
        MouseArea {
            anchors.fill: parent
            z: -1
            cursorShape: Qt.IBeamCursor
            onClicked: input.forceActiveFocus()
        }
    }

    MText {
        visible: f.hint !== ""
        Layout.fillWidth: true
        text: f.hint
        wrapMode: Text.WordWrap
        font.pixelSize: 11
        color: f.invalid ? Theme.errorColor : Theme.subtextColor
    }
}
