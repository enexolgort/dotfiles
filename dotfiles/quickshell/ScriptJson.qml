// Runs a script printing one JSON line (text, class, tooltip, and anything
// else in `data`) on a timer.
import QtQuick
import Quickshell.Io

Item {
    id: src
    required property string command
    property int interval: 60000
    property string text: ""
    property string tooltip: ""
    property var classes: []
    property var data: ({})

    function refresh() {
        proc.running = true;
    }
    function hasClass(c) {
        return classes.indexOf(c) >= 0;
    }

    Process {
        id: proc
        command: ["sh", "-c", src.command]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text.trim().split("\n").pop());
                    src.text = j.text ?? "";
                    src.tooltip = j.tooltip ?? "";
                    src.classes = [].concat(j.class ?? []);
                    src.data = j;
                } catch (e) {
                    src.text = "";
                }
            }
        }
    }

    Timer {
        interval: src.interval
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: src.refresh()
    }
}
