// Backup heartbeat along the bar's bottom edge: the last 7 days left to
// right, one beat per restic snapshot (taller for a bigger one). It goes flat
// and red once the last snapshot is over 26 h old. Dotted before the bar
// started remembering snapshots (scripts/backup-beats.sh).
import QtQuick

Item {
    id: pulse
    readonly property var d: Feeds.backups.data
    readonly property real span: 7 * 86400000
    readonly property bool missed: (d.ageHours ?? 0) > 26
    readonly property color tone: d.status === "error" || missed ? Theme.red
        : d.status === "warning" ? Theme.peach
        : d.status === "ok" ? Theme.green : Theme.overlay0

    height: 10
    visible: d.status !== undefined

    function xOf(t) {
        return width * (1 - (Date.now() - t) / span);
    }

    // A faint band, so the trace reads on any wallpaper.
    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Qt.alpha(Theme.base, hover.containsMouse ? 0.85 : 0.6)
        Behavior on color { ColorAnimation { duration: Theme.anim } }
    }

    Canvas {
        id: trace
        anchors.fill: parent
        opacity: hover.containsMouse ? 1 : 0.8
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const base = height - 2.5;
            const beats = (pulse.d.beats ?? []).map(b => ({ x: pulse.xOf(Date.parse(b.t)), added: b.added })).filter(b => b.x >= 0).sort((a, b) => a.x - b.x);
            // Memory starts at the first run or the oldest snapshot it saw, whichever is older.
            const since = Math.min(Date.parse(pulse.d.since ?? "") || Date.now(), ...(pulse.d.beats ?? []).map(b => Date.parse(b.t) - 3600000));
            const sx = Math.max(0, pulse.xOf(since));

            // Before the memory starts: unknown, not missed.
            if (sx > 0) {
                ctx.strokeStyle = Theme.subtext0;
                ctx.globalAlpha = 0.7;
                ctx.lineWidth = 1.5;
                ctx.setLineDash([3, 4]);
                ctx.beginPath();
                ctx.moveTo(0, base);
                ctx.lineTo(sx, base);
                ctx.stroke();
                ctx.setLineDash([]);
            }

            const lastX = beats.length ? beats[beats.length - 1].x : sx;

            ctx.globalAlpha = 1;
            ctx.lineWidth = 1.6;
            ctx.lineJoin = "round";
            ctx.strokeStyle = pulse.d.status === "ok" || pulse.d.status === "warning" ? (pulse.d.status === "ok" ? Theme.green : Theme.peach) : pulse.tone;
            ctx.beginPath();
            ctx.moveTo(sx, base);
            for (const b of beats) {
                const amp = 4 + Math.min(4, Math.max(0, Math.log10(b.added + 1) - 6));
                ctx.lineTo(b.x - 5, base);
                ctx.lineTo(b.x - 3, base + 1);
                ctx.lineTo(b.x - 1, base - amp);
                ctx.lineTo(b.x + 1, base + 1.5);
                ctx.lineTo(b.x + 3, base);
            }
            ctx.lineTo(pulse.missed ? lastX + 3 : width, base);
            ctx.stroke();

            // Flatline since the missed backup.
            if (pulse.missed) {
                ctx.strokeStyle = Theme.red;
                ctx.lineWidth = 1.5;
                ctx.beginPath();
                ctx.moveTo(lastX + 3, base);
                ctx.lineTo(width, base);
                ctx.stroke();
            }
        }

        Connections {
            target: Feeds.backups
            function onDataChanged() {
                trace.requestPaint();
            }
        }
        onWidthChanged: requestPaint()
    }

    // "Now": a dot like a monitor's sweep, pulsing in the health colour.
    Rectangle {
        anchors.right: parent.right
        y: parent.height - 2.5 - height / 2
        width: 4
        height: 4
        radius: 2
        color: pulse.tone
        SequentialAnimation on opacity {
            loops: Animation.Infinite
            NumberAnimation { from: 1; to: 0.2; duration: pulse.missed ? 400 : 1000; easing.type: Easing.InOutSine }
            NumberAnimation { from: 0.2; to: 1; duration: pulse.missed ? 400 : 1000; easing.type: Easing.InOutSine }
        }
    }

    // Repaint hourly so the trace slides left.
    Timer {
        interval: 3600000
        running: true
        repeat: true
        onTriggered: trace.requestPaint()
    }

    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        onClicked: Feeds.backups.refresh()
    }

    Tooltip {
        target: hover
        show: hover.containsMouse
        text: "<b>Backups</b>  " + (pulse.d.status ?? "?")
            + (pulse.d.ageHours != null ? "\nLast snapshot " + Math.round(pulse.d.ageHours) + " h ago" : "")
            + "\n" + (pulse.d.count ?? 0) + " snapshots" + (pulse.d.drive != null ? ", drive " + pulse.d.drive + "% full" : "")
            + (pulse.d.problems ?? []).map(p => "\n• " + p).join("")
            + "\n\nOne beat per snapshot, last 7 days · Click: refresh"
    }
}
