import QtQuick

Rectangle {
    id: b

    property alias icon: ic.text
    property int size: 32
    property bool active: false
    property color activeColor: Theme.primary
    property color activeIconColor: Theme.textOnPrimary
    property color baseColor: "transparent"
    signal clicked

    implicitWidth: size
    implicitHeight: size
    radius: size / 2
    color: active ? activeColor
        : ma.containsMouse ? Theme.withAlpha(Theme.textColor, 0.10) : baseColor
    Behavior on color { ColorAnimation { duration: Theme.animMs } }

    MIcon {
        id: ic
        anchors.centerIn: parent
        size: Math.round(b.size * 0.55)
        fill: b.active ? 1 : 0
        color: b.active ? b.activeIconColor : Theme.textColor
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: b.clicked()
    }
}
