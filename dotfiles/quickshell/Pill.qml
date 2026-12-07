// A floating rounded group; the bar is three of them.
import QtQuick

Rectangle {
    id: pill
    default property alias content: row.data
    property int padding: 6

    implicitWidth: row.implicitWidth + padding * 2
    implicitHeight: Theme.barHeight
    radius: Theme.radius
    color: Qt.alpha(Theme.base, 0.88)
    border.width: 1
    border.color: Qt.alpha(Theme.surface1, 0.8)

    Behavior on implicitWidth { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 2
    }
}
