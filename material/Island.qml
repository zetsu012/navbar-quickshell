import QtQuick
import QtQuick.Layouts

// Rounded "pill" that holds bar items.
Rectangle {
    id: root

    default property alias content: row.data
    property alias spacing: row.spacing
    property int padding: 14
    property bool clickable: false
    signal clicked(var mouse)

    implicitWidth: row.implicitWidth + padding * 2
    implicitHeight: 34
    radius: height / 2
    color: clickable && area.containsMouse
        ? Theme.withAlpha(Theme.surfaceContainerHigh, 0.96)
        : Theme.withAlpha(Theme.surfaceContainer, Theme.barOpacity)
    Behavior on color { ColorAnimation { duration: Theme.animMs } }
    Behavior on implicitWidth { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.clickable
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => root.clicked(mouse)
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 10
    }
}
