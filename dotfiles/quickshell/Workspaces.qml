// Hyprland workspaces: the focused one is a wide mauve pill, others dots.
import QtQuick
import Quickshell.Hyprland

Row {
    id: ws
    spacing: 4
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    leftPadding: 4
    rightPadding: 4

    Repeater {
        model: Hyprland.workspaces

        delegate: MouseArea {
            id: cell
            required property var modelData
            readonly property bool focused: Hyprland.focusedWorkspace?.id === modelData.id
            visible: modelData.id > 0
            implicitWidth: focused ? 30 : 20
            implicitHeight: 20
            anchors.verticalCenter: parent.verticalCenter
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: modelData.activate()
            Behavior on implicitWidth { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutBack } }

            Rectangle {
                anchors.fill: parent
                radius: 10
                color: cell.modelData.urgent ? Theme.red
                     : cell.focused ? Theme.mauve
                     : cell.containsMouse ? Theme.surface1
                     : cell.modelData.active ? Theme.surface1 : Theme.surface0
                Behavior on color { ColorAnimation { duration: Theme.anim } }
            }
            Text {
                anchors.centerIn: parent
                text: cell.modelData.name
                color: cell.focused || cell.modelData.urgent ? Theme.crust : Theme.subtext0
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 1
                font.bold: cell.focused
            }
        }
    }

    // Scroll anywhere on the strip to move between workspaces.
    WheelHandler {
        onWheel: event => {
            const dir = event.angleDelta.y > 0 ? "e+1" : "e-1";
            Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.focus({ workspace = "${dir}" })` : `workspace ${dir}`);
        }
    }
}
