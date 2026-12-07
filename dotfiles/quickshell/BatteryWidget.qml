// Laptop battery (hidden without one). Click: the last 24 h of charge and
// power draw (scripts/battery-info.sh, from UPower), battery health, and the
// apps using the most CPU, which is most of what drains it.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

BarButton {
    id: battery
    readonly property var dev: UPower.displayDevice
    // UPower reports 0-100; some versions of the binding normalise to 0-1.
    readonly property real pct: dev ? (dev.percentage > 1 ? dev.percentage : dev.percentage * 100) : 0
    readonly property bool charging: dev?.state === UPowerDeviceState.Charging || dev?.state === UPowerDeviceState.FullyCharged
    readonly property string eta: duration(charging ? dev?.timeToFull : dev?.timeToEmpty)
    readonly property real watts: Math.abs(dev?.changeRate ?? 0)
    property var info: ({})

    function duration(s) {
        return s > 0 ? Math.floor(s / 3600) + " h " + Math.round(s % 3600 / 60) + " min" : "";
    }

    visible: dev !== null && dev.isLaptopBattery
    text: (charging ? "\u{f0084}" : ["\u{f007a}", "\u{f007c}", "\u{f007e}", "\u{f12a3}", "\u{f0079}"][Math.min(4, Math.floor(pct / 20))]) + " " + Math.round(pct) + "%"
    color: charging ? Theme.teal : pct <= 10 ? Theme.red : pct <= 25 ? Theme.peach : Theme.green
    tooltip: popup.open ? "" : Math.round(pct) + "%" + (eta ? (charging ? " · full in " : " · ") + eta + (charging ? "" : " left") : "")
        + (UPower.onBattery ? "\nOn battery" : "\nPlugged in") + "\nClick: history and usage"
    padding: 6
    onLeftClicked: popup.open = !popup.open

    Process {
        id: fetch
        command: [Run.scripts + "battery-info.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    battery.info = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
    Timer {
        interval: 5000
        running: popup.open
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!fetch.running) fetch.running = true
    }

    PopupPanel {
        id: popup
        target: battery

        Column {
            width: 360
            spacing: 10

            // Now.
            Row {
                spacing: 12
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(battery.pct) + "%"
                    color: battery.color
                    font.family: Theme.font
                    font.pixelSize: 34
                    font.weight: Font.Light
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Text {
                        text: battery.dev?.state === UPowerDeviceState.FullyCharged ? "Full, plugged in"
                            : battery.charging ? "Charging" + (battery.eta ? ", full in " + battery.eta : "")
                            : UPower.onBattery ? (battery.eta ? battery.eta + " left" : "On battery") : "Plugged in, not charging"
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                    }
                    Text {
                        text: battery.watts > 0 ? (battery.charging ? "Charging at " : "Drawing ") + battery.watts.toFixed(1) + " W" : ""
                        visible: text !== ""
                        color: Theme.subtext0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 1
                    }
                }
            }

            // The last 24 hours.
            Item {
                id: chart
                width: parent.width
                height: 130
                readonly property var charge: battery.info.charge ?? []
                readonly property var rate: battery.info.rate ?? []
                readonly property real now: Date.now() / 1000
                readonly property real from: now - 86400
                readonly property real maxRate: Math.max(10, ...rate.map(r => r.v))
                readonly property real plotH: height - 18
                function xOf(t) {
                    return (t - from) / 86400 * width;
                }
                onChargeChanged: canvas.requestPaint()
                onRateChanged: canvas.requestPaint()

                Canvas {
                    id: canvas
                    anchors.fill: parent
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        const w = width, h = chart.plotH;
                        // Grid: 25 % steps, and every 6 hours.
                        ctx.strokeStyle = String(Theme.surface1);
                        ctx.lineWidth = 1;
                        for (const p of [0, 0.25, 0.5, 0.75, 1]) {
                            ctx.beginPath();
                            ctx.moveTo(0, Math.round(h * (1 - p)) + 0.5);
                            ctx.lineTo(w, Math.round(h * (1 - p)) + 0.5);
                            ctx.stroke();
                        }
                        const pts = chart.charge.filter(c => c.t >= chart.from - 3600);
                        if (pts.length === 0)
                            return;
                        // Carry the line on to now.
                        pts.push({ t: chart.now, v: battery.pct, s: battery.charging ? 1 : 2 });
                        const X = t => Math.max(0, chart.xOf(t)), Y = v => h * (1 - v / 100);
                        // Charging stretches, shaded.
                        ctx.fillStyle = String(Qt.alpha(Theme.green, 0.12));
                        for (let i = 0; i < pts.length - 1; i++)
                            if (pts[i].s === 1 || pts[i].s === 4)
                                ctx.fillRect(X(pts[i].t), 0, X(pts[i + 1].t) - X(pts[i].t), h);
                        // Charge: area and line.
                        const grad = ctx.createLinearGradient(0, 0, 0, h);
                        grad.addColorStop(0, String(Qt.alpha(battery.color, 0.35)));
                        grad.addColorStop(1, String(Qt.alpha(battery.color, 0.02)));
                        ctx.beginPath();
                        ctx.moveTo(X(pts[0].t), h);
                        for (const p of pts)
                            ctx.lineTo(X(p.t), Y(p.v));
                        ctx.lineTo(X(pts[pts.length - 1].t), h);
                        ctx.closePath();
                        ctx.fillStyle = grad;
                        ctx.fill();
                        ctx.beginPath();
                        pts.forEach((p, i) => i ? ctx.lineTo(X(p.t), Y(p.v)) : ctx.moveTo(X(p.t), Y(p.v)));
                        ctx.strokeStyle = String(battery.color);
                        ctx.lineWidth = 2;
                        ctx.stroke();
                        // Power draw, thin, against its own scale.
                        const rs = chart.rate.filter(r => r.t >= chart.from);
                        if (rs.length > 1) {
                            ctx.beginPath();
                            rs.forEach((r, i) => {
                                const x = X(r.t), y = h * (1 - r.v / chart.maxRate);
                                i ? ctx.lineTo(x, y) : ctx.moveTo(x, y);
                            });
                            ctx.strokeStyle = String(Qt.alpha(Theme.mauve, 0.6));
                            ctx.lineWidth = 1;
                            ctx.stroke();
                        }
                    }
                }
                // Hours along the bottom.
                Repeater {
                    model: 5
                    delegate: Text {
                        required property int index
                        readonly property real t: chart.from + index * 21600
                        x: Math.max(0, Math.min(chart.width - implicitWidth, chart.xOf(t) - implicitWidth / 2))
                        y: chart.plotH + 3
                        text: index === 4 ? "now" : new Date(t * 1000).toLocaleTimeString(Qt.locale(), "HH:mm")
                        color: Theme.overlay0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 3
                    }
                }
                // Hover: the value at that time.
                MouseArea {
                    id: hover
                    width: parent.width
                    height: chart.plotH
                    hoverEnabled: true
                    readonly property real t: chart.from + mouseX / width * 86400
                    function at(list) {
                        let best = null;
                        for (const p of list)
                            if (p.t <= t)
                                best = p;
                        return best;
                    }
                    Rectangle {
                        visible: hover.containsMouse
                        x: hover.mouseX
                        width: 1
                        height: parent.height
                        color: Theme.overlay0
                    }
                    Rectangle {
                        visible: hover.containsMouse && chart.charge.length > 0
                        x: Math.min(hover.width - width, Math.max(0, hover.mouseX + 8))
                        y: 4
                        width: tip.implicitWidth + 12
                        height: tip.implicitHeight + 8
                        radius: 6
                        color: Theme.mantle
                        border.width: 1
                        border.color: Theme.surface1
                        Text {
                            id: tip
                            anchors.centerIn: parent
                            readonly property var c: hover.containsMouse ? hover.at(chart.charge) : null
                            readonly property var r: hover.containsMouse ? hover.at(chart.rate) : null
                            text: new Date(hover.t * 1000).toLocaleTimeString(Qt.locale(), "HH:mm")
                                + (c ? "  ·  " + Math.round(c.v) + "%" : "") + (r && r.v > 0 ? "  ·  " + r.v.toFixed(1) + " W" : "")
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 2
                        }
                    }
                }
            }
            Text {
                textFormat: Text.StyledText
                text: "<font color=\"" + battery.color + "\">━</font> charge   <font color=\"" + Theme.mauve + "\">━</font> power, up to "
                    + Math.round(chart.maxRate) + " W   <font color=\"" + Theme.green + "\">█</font> plugged in"
                color: Theme.overlay0
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 3
            }

            // Health.
            Text {
                visible: battery.info.health != null
                text: "\u{f0091}  Health " + Math.round(Math.min(1, battery.info.health ?? 0) * 100) + "%"
                    + (battery.info.full ? " (holds " + battery.info.full.toFixed(0) + " Wh)" : "")
                    + (battery.info.cycles ? " · " + battery.info.cycles + " charge cycles" : "")
                color: (battery.info.health ?? 1) < 0.7 ? Theme.peach : Theme.subtext0
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 1
            }

            // Busiest apps.
            Text {
                topPadding: 4
                text: "USING THE MOST CPU"
                color: Theme.subtext0
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 2
                font.bold: true
                font.letterSpacing: 2
            }
            Repeater {
                model: battery.info.apps ?? []
                delegate: Row {
                    id: appRow
                    required property var modelData
                    width: parent.width
                    spacing: 10
                    Text {
                        width: 120
                        elide: Text.ElideRight
                        text: appRow.modelData.name
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 1
                    }
                    // A full bar is one whole core.
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 120 - 60 - 20
                        height: 5
                        radius: 2.5
                        color: Theme.surface1
                        Rectangle {
                            width: parent.width * Math.min(1, appRow.modelData.cpu / 100)
                            height: parent.height
                            radius: 2.5
                            color: appRow.modelData.cpu > 50 ? Theme.peach : Theme.blue
                            Behavior on width { NumberAnimation { duration: 400 } }
                        }
                    }
                    Text {
                        width: 60
                        horizontalAlignment: Text.AlignRight
                        text: appRow.modelData.cpu.toFixed(0) + " %"
                        color: Theme.subtext0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 1
                    }
                }
            }
            Text {
                visible: (battery.info.apps ?? []).length === 0
                text: fetch.running && !battery.info.apps ? "Measuring…" : "Nothing busy."
                color: Theme.overlay0
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 1
            }
        }
    }
}
