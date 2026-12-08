import QtQuick
import QtQuick.Layouts

Rectangle {
    id: t

    property string icon
    property string label
    property string sub: ""
    property bool on: false
    property bool expandable: false     // shows a chevron; click it (or right-click) to expand
    signal clicked
    signal expand

    Layout.fillWidth: true
    implicitHeight: 62
    radius: on ? 20 : 31
    color: on ? Theme.primary : (ma.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)
    Behavior on color { ColorAnimation { duration: Theme.animMs } }
    Behavior on radius { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => mouse.button === Qt.RightButton && t.expandable ? t.expand() : t.clicked()
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 12
        spacing: 12

        MIcon {
            text: t.icon
            size: 22
            fill: t.on ? 1 : 0
            color: t.on ? Theme.textOnPrimary : Theme.textColor
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            MText {
                Layout.fillWidth: true
                text: t.label
                font.weight: Font.DemiBold
                color: t.on ? Theme.textOnPrimary : Theme.textColor
            }
            MText {
                Layout.fillWidth: true
                visible: text !== ""
                text: t.sub
                font.pixelSize: 11
                color: t.on ? Theme.withAlpha(Theme.textOnPrimary, 0.8) : Theme.subtextColor
            }
        }
        Rectangle {
            visible: t.expandable
            implicitWidth: 34
            implicitHeight: 34
            radius: 17
            color: chevMa.containsMouse
                ? Theme.withAlpha(t.on ? Theme.textOnPrimary : Theme.textColor, 0.14) : "transparent"
            MIcon {
                anchors.centerIn: parent
                text: "chevron_right"
                size: 20
                color: t.on ? Theme.textOnPrimary : Theme.textColor
            }
            MouseArea {
                id: chevMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: t.expand()
            }
        }
    }

}
