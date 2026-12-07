// System tray. Click: activate, right-click: the app's menu.
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets

Row {
    spacing: 4
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    leftPadding: 4
    rightPadding: 4

    Repeater {
        model: SystemTray.items

        delegate: MouseArea {
            id: item
            required property var modelData
            implicitWidth: 22
            implicitHeight: 22
            anchors.verticalCenter: parent.verticalCenter
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton || modelData.onlyMenu) {
                    if (modelData.hasMenu) menu.open();
                } else if (mouse.button === Qt.MiddleButton) {
                    modelData.secondaryActivate();
                } else {
                    modelData.activate();
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: 6
                color: Theme.surface0
                opacity: item.containsMouse ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.anim } }
            }
            IconImage {
                anchors.centerIn: parent
                implicitSize: 16
                source: item.modelData.icon
            }
            QsMenuAnchor {
                id: menu
                menu: item.modelData.menu
                anchor.item: item
                anchor.rect.y: item.height + 6
            }
            Tooltip {
                target: item
                text: item.modelData.tooltipTitle || item.modelData.title || item.modelData.id
                show: item.containsMouse
            }
        }
    }
}
