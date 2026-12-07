// Fleet constellation: this host in the middle, the other Linux tailnet hosts
// seen in the last week around it. Hosts come from `tailscale status --json` (online, traffic,
// direct or relayed link); their services and health from Homepage, through
// Feeds.fleet (scripts/fleet-status.sh). Particles on a link follow its
// traffic; this host breathes at its CPU load. No per-host CPU elsewhere:
// nothing on the other hosts exports it.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

PopupPanel {
    id: map
    padding: 10

    property var hosts: []      // { name, ip, online, lastSeen, direct, rate, self }
    property var prev: ({})     // name -> { bytes, t }
    property string selected: ""
    property string hovered: ""
    readonly property var services: Feeds.fleet.data.services ?? []
    readonly property string focus: hovered !== "" ? hovered : selected
    readonly property var focusHost: hosts.find(h => h.name === focus) ?? null

    function servicesOf(name) {
        return services.filter(s => s.group === name);
    }
    function health(h) {
        if (!h.online)
            return Theme.overlay0;
        const s = servicesOf(h.name);
        if (s.length === 0)
            return Theme.lavender;
        const up = s.filter(x => x.up).length;
        return up === s.length ? Theme.green : up === 0 ? Theme.red : Theme.peach;
    }
    function human(bps) {
        return bps >= 1048576 ? (bps / 1048576).toFixed(1) + " MB/s" : bps >= 1024 ? Math.round(bps / 1024) + " kB/s" : Math.round(bps) + " B/s";
    }
    function ago(iso) {
        const d = (Date.now() - Date.parse(iso)) / 1000;
        return d < 3600 ? Math.round(d / 60) + " min" : d < 172800 ? Math.round(d / 3600) + " h" : Math.round(d / 86400) + " days";
    }

    function parse(text) {
        let j;
        try {
            j = JSON.parse(text);
        } catch (e) {
            return;
        }
        const now = Date.now() / 1000;
        const next = {};
        const list = [{ name: j.Self.HostName, ip: j.Self.TailscaleIPs?.[0] ?? "", online: true, lastSeen: "", direct: true, rate: 0, self: true }];
        for (const p of Object.values(j.Peer ?? {})) {
            // Gone over a week: retired machines still on the tailnet.
            if (p.OS !== "linux" || (!p.Online && Date.now() - Date.parse(p.LastSeen) > 7 * 86400000))
                continue;
            const bytes = (p.RxBytes ?? 0) + (p.TxBytes ?? 0);
            const old = map.prev[p.HostName];
            const rate = old && now > old.t ? Math.max(0, (bytes - old.bytes) / (now - old.t)) : 0;
            next[p.HostName] = { bytes, t: now };
            list.push({ name: p.HostName, ip: p.TailscaleIPs?.[0] ?? "", online: p.Online, lastSeen: p.LastSeen, direct: (p.CurAddr ?? "") !== "", rate, self: false });
        }
        map.prev = next;
        // Online first, then by name, so the ring keeps its order.
        map.hosts = [list[0]].concat(list.slice(1).sort((a, b) => (b.online - a.online) || a.name.localeCompare(b.name)));
    }

    Process {
        id: ts
        command: ["tailscale", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: map.parse(text)
        }
    }
    Timer {
        interval: 2000
        running: map.open
        repeat: true
        triggeredOnStart: true
        onTriggered: ts.running = true
    }
    onOpenChanged: if (open) Feeds.fleet.refresh()

    Item {
        id: sky
        width: 560
        height: 384 + details.height
        Behavior on height { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }

        readonly property real cx: width / 2
        readonly property real cy: 190
        readonly property real rx: 210
        readonly property real ry: 140
        readonly property var peers: map.hosts.slice(1)

        function pos(i) {
            const a = -Math.PI / 2 + 2 * Math.PI * i / Math.max(1, peers.length);
            return { x: cx + rx * Math.cos(a), y: cy + ry * Math.sin(a) };
        }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius - 4
            gradient: Gradient {
                GradientStop { position: 0; color: Theme.crust }
                GradientStop { position: 1; color: Theme.base }
            }
        }

        // Background stars.
        Repeater {
            model: 70
            delegate: Rectangle {
                required property int index
                x: Math.random() * sky.width
                y: Math.random() * 380
                width: Math.random() < 0.15 ? 2 : 1
                height: width
                radius: width
                color: Theme.subtext0
                opacity: 0.2
                SequentialAnimation on opacity {
                    running: map.open
                    loops: Animation.Infinite
                    PauseAnimation { duration: Math.random() * 3000 }
                    NumberAnimation { to: 0.7; duration: 900 + Math.random() * 1500; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0.15; duration: 900 + Math.random() * 1500; easing.type: Easing.InOutSine }
                }
            }
        }

        // Links and their traffic particles.
        Canvas {
            id: links
            anchors.fill: parent
            property real phase: 0
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                sky.peers.forEach((h, i) => {
                    const p = sky.pos(i);
                    const hot = map.focus === h.name;
                    ctx.strokeStyle = h.online ? map.health(h) : Theme.surface1;
                    ctx.globalAlpha = h.online ? (hot ? 0.8 : 0.35) : 0.25;
                    ctx.lineWidth = hot ? 2 : 1;
                    // Relayed through a DERP server: dashed.
                    ctx.setLineDash(h.online && !h.direct ? [5, 4] : []);
                    ctx.beginPath();
                    ctx.moveTo(sky.cx, sky.cy);
                    ctx.lineTo(p.x, p.y);
                    ctx.stroke();
                    if (!h.online || h.rate < 64)
                        return;
                    // More traffic, more and faster particles (log scale).
                    const level = Math.min(1, Math.log10(h.rate) / 7);
                    const n = 1 + Math.round(level * 5);
                    ctx.setLineDash([]);
                    ctx.globalAlpha = 0.9;
                    ctx.fillStyle = map.health(h);
                    for (let k = 0; k < n; k++) {
                        const t = (links.phase * (0.4 + level * 1.6) + k / n) % 1;
                        ctx.beginPath();
                        ctx.arc(sky.cx + (p.x - sky.cx) * t, sky.cy + (p.y - sky.cy) * t, 1.5 + level * 1.5, 0, 2 * Math.PI);
                        ctx.fill();
                    }
                });
            }
            Timer {
                interval: 40
                running: map.open
                repeat: true
                onTriggered: {
                    links.phase = (links.phase + 0.02) % 1000;
                    links.requestPaint();
                }
            }
        }

        // One star per host.
        Repeater {
            model: map.hosts
            delegate: Item {
                id: node
                required property var modelData
                required property int index
                readonly property var h: modelData
                readonly property var p: h.self ? { x: sky.cx, y: sky.cy } : sky.pos(index - 1)
                readonly property color c: h.self ? Theme.mauve : map.health(h)
                readonly property var svc: map.servicesOf(h.name)
                readonly property real size: h.self ? 30 : 20 + Math.min(svc.length, 8)
                x: p.x - width / 2
                y: p.y - height / 2
                width: 90
                height: 90

                // Halo: breathes while online; this host breathes at its CPU load.
                Rectangle {
                    anchors.centerIn: parent
                    width: node.size * 2.2
                    height: width
                    radius: width / 2
                    color: node.c
                    opacity: 0.12
                    visible: node.h.online
                    SequentialAnimation on scale {
                        running: map.open && node.h.online
                        loops: Animation.Infinite
                        NumberAnimation { from: 0.8; to: 1.15; duration: node.h.self ? 1800 - 1400 * Stats.cpu : 1600; easing.type: Easing.InOutSine }
                        NumberAnimation { from: 1.15; to: 0.8; duration: node.h.self ? 1800 - 1400 * Stats.cpu : 1600; easing.type: Easing.InOutSine }
                    }
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: node.size
                    height: width
                    radius: width / 2
                    color: node.h.online ? node.c : "transparent"
                    border.width: node.h.online ? 0 : 1.5
                    border.color: node.c
                    scale: area.containsMouse || map.selected === node.h.name ? 1.2 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutBack } }

                    Text {
                        anchors.centerIn: parent
                        visible: node.h.self
                        text: Math.round(Stats.cpu * 100)
                        color: Theme.crust
                        font.family: Theme.font
                        font.pixelSize: 10
                        font.bold: true
                    }
                }

                // Services orbit their host: one moon each, green when up.
                Item {
                    anchors.centerIn: parent
                    id: orbit
                    width: node.size + 18
                    height: width
                    visible: node.h.online
                    RotationAnimation on rotation {
                        running: map.open
                        loops: Animation.Infinite
                        from: 0
                        to: 360
                        duration: 14000 + node.index * 2300
                    }
                    Repeater {
                        model: node.svc
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            readonly property real a: 2 * Math.PI * index / node.svc.length
                            x: orbit.width / 2 * (1 + Math.cos(a)) - 2.5
                            y: orbit.width / 2 * (1 + Math.sin(a)) - 2.5
                            width: 5
                            height: 5
                            radius: 2.5
                            color: modelData.up ? Theme.green : Theme.red
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.verticalCenter
                    anchors.topMargin: node.size / 2 + 12
                    text: node.h.name
                    color: node.h.online ? Theme.text : Theme.overlay0
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize - 1
                    font.bold: node.h.self || map.focus === node.h.name
                }

                MouseArea {
                    id: area
                    anchors.centerIn: parent
                    width: node.size + 24
                    height: width
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onContainsMouseChanged: map.hovered = containsMouse ? node.h.name : (map.hovered === node.h.name ? "" : map.hovered)
                    onClicked: map.selected = map.selected === node.h.name ? "" : node.h.name
                }
            }
        }

        // Details of the hovered or selected host, its services as links.
        Rectangle {
            id: details
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 8
            height: map.focusHost === null ? 56 : detailCol.implicitHeight + 16
            radius: Theme.radius - 4
            color: Qt.alpha(Theme.mantle, 0.9)
            border.width: 1
            border.color: Theme.surface0

            Text {
                visible: map.focusHost === null
                anchors.centerIn: parent
                text: map.hosts.filter(h => h.online).length + "/" + map.hosts.length + " hosts online  ·  "
                    + map.services.filter(s => s.up).length + "/" + map.services.length + " services up\nClick a host for its services"
                horizontalAlignment: Text.AlignHCenter
                color: Theme.subtext0
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 1
            }

            Column {
                id: detailCol
                visible: map.focusHost !== null
                x: 8
                y: 8
                width: parent.width - 16
                spacing: 6

                Text {
                    readonly property var h: map.focusHost
                    text: !h ? "" : "<b>" + h.name + "</b>  " + h.ip + "  ·  "
                        + (h.self ? "this machine, CPU " + Math.round(Stats.cpu * 100) + "%"
                           : h.online ? (h.direct ? "direct" : "relayed") + ", " + map.human(h.rate)
                           : "offline, seen " + map.ago(h.lastSeen) + " ago")
                    textFormat: Text.StyledText
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize - 1
                }
                Flow {
                    width: parent.width
                    spacing: 4
                    Repeater {
                        model: map.focusHost ? map.servicesOf(map.focusHost.name) : []
                        delegate: BarButton {
                            required property var modelData
                            implicitHeight: 20
                            padding: 6
                            text: (modelData.up ? "● " : "○ ") + modelData.name
                            color: modelData.up ? Theme.green : Theme.red
                            fontScale: 0.9
                            tooltip: ""
                            onLeftClicked: {
                                map.open = false;
                                Run.sh("xdg-open '" + modelData.href + "'");
                            }
                        }
                    }
                }
            }
        }
    }
}
