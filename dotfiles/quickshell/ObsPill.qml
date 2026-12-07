// OBS stream pill, fed by hypr/scripts/obs-stream.mjs.
// Live: click starts/stops (asks first), right-click picks a scene. Mic: click mutes.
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
