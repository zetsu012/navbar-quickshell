import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications

Rectangle {
    id: card

    property var notif: null
    property bool popup: false
    property var now: new Date()
    signal timedOut

    readonly property bool critical: notif?.urgency === NotificationUrgency.Critical
    readonly property var actions: Array.from(notif?.actions ?? []).filter(a => a.identifier !== "default")
    readonly property string iconSrc: {
        const img = notif?.image ?? "";
        if (img) return img;
        const a = notif?.appIcon ?? "";
        if (!a) return "";
        if (a.startsWith("/")) return "file://" + a;
        if (a.startsWith("file://") || a.startsWith("image://")) return a;
        return Quickshell.iconPath(a, true);
    }

    implicitHeight: content.implicitHeight + 26
    radius: 22
    color: popup ? Theme.withAlpha(Theme.surface, 0.97) : Theme.surfaceContainer
    border.width: popup ? 1 : 0
    border.color: critical ? Theme.errorColor : Theme.withAlpha(Theme.primary, 0.30)

    transform: Translate { id: slide; x: card.popup ? 420 : 0 }
    NumberAnimation { id: slideIn; target: slide; property: "x"; to: 0; duration: 280; easing.type: Easing.OutCubic }
    Component.onCompleted: if (popup) slideIn.start()

    Timer {
        running: card.popup && !card.critical && !hover.containsMouse
        interval: 6000
        onTriggered: card.timedOut()
    }

    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: mouse => {
            if (!card.notif) return;
            if (mouse.button === Qt.MiddleButton) { card.notif.dismiss(); return; }
            const def = Array.from(card.notif.actions ?? []).find(a => a.identifier === "default");
            if (def) def.invoke();
            else if (card.popup) card.timedOut();
        }
    }

    RowLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 13
        spacing: 12

        Rectangle {
            Layout.alignment: Qt.AlignTop
            implicitWidth: 40
            implicitHeight: 40
            radius: 20
            clip: true
            color: card.critical ? Theme.errorColor : Theme.primaryContainer

            IconImage {
                anchors.fill: parent
                anchors.margins: card.notif?.image ? 0 : 7
                source: card.iconSrc
                visible: card.iconSrc !== ""
            }
            MIcon {
                anchors.centerIn: parent
                visible: card.iconSrc === ""
                text: card.critical ? "priority_high" : "notifications"
                fill: 1
                color: card.critical ? Theme.textOnError : Theme.textColor
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                MText {
                    Layout.fillWidth: true
                    text: card.notif?.appName || "Notification"
                    font.pixelSize: 11
                    color: Theme.subtextColor
                }
                MText {
                    text: card.popup ? "now" : Notifs.timeAgo(card.notif, card.now)
                    font.pixelSize: 11
                    color: Theme.subtextColor
                }
                IconBtn {
                    icon: "close"
                    size: 22
                    onClicked: card.notif?.dismiss()
                }
            }

            MText {
                Layout.fillWidth: true
                text: card.notif?.summary ?? ""
                font.pixelSize: 14
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
                maximumLineCount: 2
            }

            MText {
                Layout.fillWidth: true
                visible: text !== ""
                text: card.notif?.body ?? ""
                textFormat: Text.StyledText
                color: Theme.subtextColor
                wrapMode: Text.Wrap
                maximumLineCount: card.popup ? 3 : 6
            }

            Flow {
                Layout.fillWidth: true
                Layout.topMargin: 4
                visible: card.actions.length > 0
                spacing: 6

                Repeater {
                    model: card.actions
                    delegate: Rectangle {
                        id: chip
                        required property var modelData
                        implicitWidth: chipText.implicitWidth + 24
                        implicitHeight: 30
                        radius: 15
                        color: chipMa.containsMouse ? Theme.primary : Theme.surfaceContainerHighest
                        MText {
                            id: chipText
                            anchors.centerIn: parent
                            text: chip.modelData.text
                            font.pixelSize: 12
                            color: chipMa.containsMouse ? Theme.textOnPrimary : Theme.textColor
                        }
                        MouseArea {
                            id: chipMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: chip.modelData.invoke()
                        }
                    }
                }
            }
        }
    }
}
