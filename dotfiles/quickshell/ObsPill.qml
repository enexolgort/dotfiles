// OBS stream pill, fed by hypr/scripts/obs-stream.mjs.
// Live: click starts/stops (asks first), right-click picks a scene. Mic: click mutes.
// While live, its bottom edge is the hype meter (Obs.hype).
import QtQuick

Rectangle {
    id: pill
    visible: Obs.running
    implicitWidth: row.implicitWidth + 8
    implicitHeight: Theme.barHeight
    radius: Theme.radius
    color: Qt.alpha(Theme.base, 0.88)
    border.width: 1
    border.color: Obs.isLive ? (Obs.isWarn ? Theme.peach : Theme.red) : Qt.alpha(Theme.surface1, 0.8)
    Behavior on border.color { ColorAnimation { duration: Theme.anim } }

    // Soft glow that breathes while live.
    Rectangle {
        anchors.fill: parent
        anchors.margins: -3
        radius: parent.radius + 3
        color: "transparent"
        border.width: 3
        border.color: Obs.isWarn ? Theme.peach : Theme.red
        visible: Obs.isLive
        SequentialAnimation on opacity {
            running: Obs.isLive
            loops: Animation.Infinite
            NumberAnimation { from: 0.15; to: 0.7; duration: 1100; easing.type: Easing.InOutSine }
            NumberAnimation { from: 0.7; to: 0.15; duration: 1100; easing.type: Easing.InOutSine }
        }
    }

    // Hype meter: fills from the bottom-left edge, glows near full.
    Rectangle {
        visible: Obs.isLive
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 6
        anchors.bottomMargin: 2
        height: 3
        radius: 1.5
        width: (parent.width - 12) * Obs.hype
        opacity: 0.5 + 0.5 * Obs.hype
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.mauve }
            GradientStop { position: 1; color: Obs.hype > 0.8 ? Theme.yellow : Theme.pink }
        }
        Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 2

        BarButton {
            text: Obs.live.text ?? ""
            color: Obs.isLive ? Theme.crust : Obs.isRec ? Theme.red : Theme.overlay0
            background: Obs.isLive ? (Obs.isWarn ? Theme.peach : Theme.red) : "transparent"
            bold: Obs.isLive
            tooltip: (Obs.live.tooltip ?? "") + "\n\nClick: start/stop stream · Right-click: switch scene"
            onLeftClicked: Run.script("obs-stream.mjs live")
            onRightClicked: Run.script("obs-scene-menu.sh")
        }
        BarButton {
            text: Obs.mic.text ?? ""
            color: Obs.micMuted ? Theme.crust : Theme.green
            background: Obs.micMuted ? Theme.red : "transparent"
            bold: Obs.micMuted
            tooltip: Obs.mic.tooltip ?? ""
            onLeftClicked: Run.script("obs-stream.mjs mic")
        }
    }
}
