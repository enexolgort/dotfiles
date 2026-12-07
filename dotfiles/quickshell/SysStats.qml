// CPU with a small history graph, memory and CPU temperature.
import QtQuick

Row {
    spacing: 2
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined

    BarButton {
        id: cpu
        text: "\uf2db  " + Math.round(Stats.cpu * 100) + "%"
        color: Stats.cpu > 0.85 ? Theme.red : Theme.blue
        tooltip: "CPU " + Math.round(Stats.cpu * 100) + "%  ·  click: btop"
        onLeftClicked: Run.sh("kitty --title btop -e btop")
        padding: 8
    }
    // History graph: one bar per 2 s sample.
    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        height: 16
        Repeater {
            model: Stats.cpuHistory
            delegate: Rectangle {
                required property var modelData
                anchors.bottom: parent.bottom
                width: 2
                height: Math.max(1, modelData * 16)
                radius: 1
                color: modelData > 0.85 ? Theme.red : Theme.blue
                opacity: 0.75
                Behavior on height { NumberAnimation { duration: 400 } }
            }
        }
    }
    BarButton {
        text: "\u{f035b} " + Math.round(Stats.mem * 100) + "%"
        color: Stats.mem > 0.9 ? Theme.red : Theme.green
        tooltip: Stats.memUsedGiB.toFixed(1) + " / " + Stats.memTotalGiB.toFixed(1) + " GiB"
        onLeftClicked: Run.sh("kitty --title btop -e btop")
    }
    BarButton {
        text: "\uf2c9 " + Math.round(Stats.temp) + "°C"
        color: Stats.temp >= 80 ? Theme.red : Theme.yellow
        tooltip: "CPU temperature: " + Stats.temp.toFixed(1) + "°C"
    }
}
