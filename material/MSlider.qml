import QtQuick
import QtQuick.Layouts

// Thick Material 3 style slider with an icon inside the filled part.
Item {
    id: s

    property real value: 0
    property string icon
    signal moved(real v)
    signal iconClicked

    Layout.fillWidth: true
    implicitHeight: 46

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.surfaceContainerHigh

        Rectangle {
            height: parent.height
            width: Math.max(height, parent.width * Math.max(0, Math.min(1, s.value)))
            radius: height / 2
            color: Theme.primary
            Behavior on width {
                enabled: !ma.pressed
                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
            }
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        function update(x) { s.moved(Math.max(0, Math.min(1, x / width))); }
        onPressed: mouse => update(mouse.x)
        onPositionChanged: mouse => { if (pressed) update(mouse.x); }
        onWheel: wheel => s.moved(Math.max(0, Math.min(1, s.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))))
    }

    MIcon {
        id: ic
        anchors.left: parent.left
        anchors.leftMargin: 13
        anchors.verticalCenter: parent.verticalCenter
        text: s.icon
        fill: 1
        color: Theme.textOnPrimary
        MouseArea {
            anchors.fill: parent
            anchors.margins: -8
            cursorShape: Qt.PointingHandCursor
            onClicked: s.iconClicked()
        }
    }

    MText {
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        text: Math.round(s.value * 100) + "%"
        font.pixelSize: 12
        font.weight: Font.DemiBold
        color: s.value > 0.88 ? Theme.textOnPrimary : Theme.subtextColor
    }
}
