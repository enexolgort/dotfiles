// One PipeWire node: name, mute button and a draggable volume bar.
import QtQuick

Column {
    id: slider
    property var node: null
    property string icon
    property string mutedIcon
    property color accent: Theme.peach
    readonly property bool muted: node?.audio?.muted ?? true
    readonly property real volume: node?.audio?.volume ?? 0
    spacing: 6

    Text {
        width: parent.width
        text: slider.node?.description ?? "—"
        elide: Text.ElideRight
        color: Theme.subtext0
        font.family: Theme.font
        font.pixelSize: Theme.fontSize - 1
    }
    Row {
        spacing: 10
        width: parent.width

        BarButton {
            text: slider.muted ? slider.mutedIcon : slider.icon
            color: slider.muted ? Theme.red : slider.accent
            fontScale: 1.3
            onLeftClicked: if (slider.node?.audio) slider.node.audio.muted = !slider.node.audio.muted
        }
        Item {
            width: parent.width - 100
            height: 24
            anchors.verticalCenter: parent.verticalCenter
            Rectangle {
                id: track
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 6
                radius: 3
                color: Theme.surface1
                Rectangle {
                    width: track.width * Math.min(1, slider.volume)
                    height: parent.height
                    radius: 3
                    color: slider.muted ? Theme.overlay0 : slider.accent
                }
                Rectangle {
                    x: track.width * Math.min(1, slider.volume) - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: drag.pressed ? 18 : 14
                    height: width
                    radius: width / 2
                    color: Theme.text
                    Behavior on width { NumberAnimation { duration: 100 } }
                }
            }
            MouseArea {
                id: drag
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                function set(x) {
                    if (slider.node?.audio) slider.node.audio.volume = Math.max(0, Math.min(1, x / width));
                }
                onPressed: mouse => set(mouse.x)
                onPositionChanged: mouse => { if (pressed) set(mouse.x) }
                onWheel: wheel => { if (slider.node?.audio) slider.node.audio.volume = Math.max(0, Math.min(1, slider.volume + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))) }
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 40
            text: Math.round(slider.volume * 100) + "%"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
        }
    }
}
