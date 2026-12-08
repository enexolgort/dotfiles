// Fleet constellation: the tailnet's Linux hosts and their services as a
// floating graph, like Obsidian's: links are springs, nodes push each other
// apart and drift; drag any node and the rest follow. State comes from
// Fleet.qml. Links show latency (thicker is faster, dashed when relayed) and
// traffic (particles); events travel to this host as pulses; activity rings
// show Ollama, Jellyfin streams and downloads; two gauges around a star show
// its CPU and memory (node-exporter); a server that goes down collapses.
// "Services" lists a server's units over SSH (scripts/fleet-units.sh), to
// restart one or read its logs. Click a host for its details and "Ask athena",
// empty sky to deselect it.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

PopupPanel {
    id: map
    padding: 10

    property string screenName: ""
    property string selected: ""
    property string hovered: ""
    readonly property string focus: hovered !== "" ? hovered : selected
    readonly property var focusHost: Fleet.hosts.find(h => h.name === focus) ?? null
    readonly property var selfName: Fleet.hosts[0]?.name ?? ""

    // --- Simulation. Nodes are plain objects mutated in place; `tick` tells
    // bindings to read them again.
    property var nodes: ({})        // id -> { id, kind, host, x, y, vx, vy, seed }
    property var edges: []          // [a, b, rest, k]
    property int tick: 0
    property string dragId: ""
    property real time: 0
    property var pulses: []         // { host, color, t0 }
    property var collapses: ({})    // host -> start time
    readonly property real w: 600
    readonly property real h: 410

    function nx(id) {
        return nodes[id]?.x ?? w / 2;
    }
    function ny(id) {
        return nodes[id]?.y ?? h / 2;
    }

    function rebuild() {
        const next = {};
        const e = [];
        const hostList = Fleet.hosts;
        const n = Math.max(1, hostList.length - 1);
        hostList.forEach((hh, i) => {
            const id = "h:" + hh.name;
            const a = -Math.PI / 2 + 2 * Math.PI * (i - 1) / n;
            next[id] = nodes[id] ?? {
                id, kind: "host", host: hh.name,
                x: hh.self ? w / 2 : w / 2 + 170 * Math.cos(a), y: hh.self ? h / 2 : h / 2 + 120 * Math.sin(a),
                vx: 0, vy: 0, seed: Math.random() * 100
            };
            if (!hh.self)
                e.push(["h:" + selfName, id, hh.online ? 135 : 170, 0.012]);
            for (const s of Fleet.servicesOf(hh.name)) {
                const sid = "s:" + s.group + "/" + s.name;
                const host = next[id];
                next[sid] = nodes[sid] ?? {
                    id: sid, kind: "svc", host: hh.name, svc: s,
                    x: host.x + (Math.random() - 0.5) * 40, y: host.y + (Math.random() - 0.5) * 40,
                    vx: 0, vy: 0, seed: Math.random() * 100
                };
                next[sid].svc = s;
                e.push([id, sid, 40, 0.05]);
            }
        });
        nodes = next;
        edges = e;
    }

    function step() {
        time += 0.016;
        const list = Object.values(nodes);
        const cx = w / 2, cy = h / 2;
        for (let i = 0; i < list.length; i++) {
            const a = list[i];
            for (let j = i + 1; j < list.length; j++) {
                const b = list[j];
                let dx = a.x - b.x, dy = a.y - b.y;
                let d2 = dx * dx + dy * dy;
                if (d2 < 1) {
                    dx = Math.random() - 0.5;
                    dy = Math.random() - 0.5;
                    d2 = 1;
                }
                const k = a.kind === "host" && b.kind === "host" ? 10000 : a.kind === "host" || b.kind === "host" ? 1400 : 260;
                const d = Math.sqrt(d2);
                const f = Math.min(k / d2, 4);
                a.vx += f * dx / d;
                a.vy += f * dy / d;
                b.vx -= f * dx / d;
                b.vy -= f * dy / d;
            }
        }
        for (const [ia, ib, rest, k] of edges) {
            const a = nodes[ia], b = nodes[ib];
            if (!a || !b)
                continue;
            const dx = b.x - a.x, dy = b.y - a.y;
            const d = Math.max(1, Math.hypot(dx, dy));
            const f = k * (d - rest);
            a.vx += f * dx / d;
            a.vy += f * dy / d;
            b.vx -= f * dx / d;
            b.vy -= f * dy / d;
        }
        for (const a of list) {
            const self = a.id === "h:" + selfName;
            const g = self ? 0.03 : 0.0015;
            a.vx += (cx - a.x) * g + 0.035 * Math.sin(time * 0.5 + a.seed);
            a.vy += (cy - a.y) * g + 0.035 * Math.cos(time * 0.43 + a.seed * 1.7);
            if (a.id === dragId) {
                a.vx = 0;
                a.vy = 0;
                continue;
            }
            a.vx *= 0.86;
            a.vy *= 0.86;
            const v = Math.hypot(a.vx, a.vy);
            if (v > 12) {
                a.vx *= 12 / v;
                a.vy *= 12 / v;
            }
            a.x = Math.max(50, Math.min(w - 50, a.x + a.vx));
            a.y = Math.max(44, Math.min(h - 40, a.y + a.vy));
        }
        tick++;
    }

    function linkWidth(name) {
        const ms = Fleet.pings[name]?.ms;
        return ms === undefined || ms === null ? 1.2 : ms < 20 ? 3.2 : ms < 80 ? 2.2 : 1.3;
    }
    function linkText(hh) {
        const p = Fleet.pings[hh.name];
        const how = hh.direct ? "direct" : "relayed" + (p && p.via !== "direct" ? " via " + p.via : "");
        return how + (p?.ms != null ? ", " + Math.round(p.ms) + " ms" : "");
    }
    // --- A server's services (fleet-units.sh), while "Services" is open.
    property bool unitsOpen: false
    property var units: []
    property string unitsHost: ""
    property string busyUnit: ""
    property string unitMsg: ""
    property string logUnit: ""
    property string logText: ""
    onFocusHostChanged: {
        if (focusHost?.name !== unitsHost) {
            units = [];
            logUnit = "";
            unitMsg = "";
            if (unitsOpen && focusHost && !focusHost.self)
                listUnits();
        }
    }
    function listUnits() {
        if (!focusHost || focusHost.self || unitList.running)
            return;
        unitsHost = focusHost.name;
        unitList.command = [Run.scripts + "fleet-units.sh", "list", unitsHost];
        unitList.running = true;
    }
    function restartUnit(u) {
        busyUnit = u;
        unitMsg = "";
        unitRestart.command = [Run.scripts + "fleet-units.sh", "restart", unitsHost, u];
        unitRestart.running = true;
    }
    function showLogs(u) {
        if (logUnit === u) {
            logUnit = "";
            return;
        }
        logUnit = u;
        logText = "Loading…";
        unitLogs.command = [Run.scripts + "fleet-units.sh", "logs", unitsHost, u];
        unitLogs.running = true;
    }
    Process {
        id: unitList
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    map.units = JSON.parse(text);
                } catch (e) {
                    map.unitMsg = "Couldn't reach " + map.unitsHost + " over SSH.";
                }
            }
        }
    }
    Process {
        id: unitRestart
        stdout: StdioCollector {
            onStreamFinished: {
                const err = text.trim();
                map.unitMsg = err === "" ? map.busyUnit.replace(/\.service$/, "") + " restarted." : err.split("\n")[0];
                map.busyUnit = "";
                map.listUnits();
            }
        }
    }
    Process {
        id: unitLogs
        stdout: StdioCollector {
            onStreamFinished: map.logText = text.trim() || "No log lines."
        }
    }
    Timer {
        interval: 10000
        running: map.open && map.unitsOpen && map.unitsHost !== ""
        repeat: true
        onTriggered: map.listUnits()
    }

    function levelColor(v) {
        return v > 0.9 ? Theme.red : v > 0.7 ? Theme.peach : v > 0.5 ? Theme.yellow : Theme.green;
    }
    function pct(v) {
        return v === null || v === undefined ? "–" : Math.round(v * 100) + " %";
    }
    function size(b) {
        return b >= 1e12 ? (b / 1e12).toFixed(1) + " TB" : Math.round(b / 1e9) + " GB";
    }
    function related(id) {
        if (focus === "")
            return true;
        const n = nodes[id];
        return n && (n.host === focus || n.host === selfName && n.kind === "host");
    }

    function askAthena(hh) {
        const svc = Fleet.servicesOf(hh.name).map(s => "- " + s.name + ": " + (s.up ? "up, " + s.latency + " ms" : "DOWN")).join("\n");
        const act = Fleet.busy(hh.name).map(b => "- " + b.text).join("\n");
        const mt = Fleet.metrics[hh.name];
        const load = !mt ? "" : "Load: CPU " + pct(mt.cpu) + " of " + mt.cpus + " cores (load average " + mt.load + "), memory " + pct(mt.mem)
            + (mt.temp ? ", hottest sensor " + Math.round(mt.temp) + " °C" : "") + ", up " + Fleet.ago(Date.now() - mt.uptime * 1000) + "\n"
            + mt.disks.map(d => "- disk " + d.mount + ": " + pct(d.used) + " of " + size(d.size)).join("\n") + "\n";
        const q = "This is the state of " + hh.name + " in my NixOS homelab, seen from my desktop over Tailscale:\n"
            + "- " + (hh.online ? "online, link " + linkText(hh) + ", traffic " + Fleet.human(hh.rate) : "offline, last seen " + Fleet.ago(hh.lastSeen) + " ago") + "\n"
            + load
            + (svc !== "" ? "Services (Homepage checks):\n" + svc + "\n" : "")
            + (act !== "" ? "Activity:\n" + act + "\n" : "")
            + "Is anything wrong, and what should I check first? Answer briefly.";
        map.open = false;
        Quickshell.execDetached(["qs", "ipc", "call", "ask", "question", q]);
    }

    onOpenChanged: {
        Fleet.watchers += open ? 1 : -1;
        if (open) {
            Feeds.fleet.refresh();
            rebuild();
        } else {
            hovered = "";
            dragId = "";
        }
    }
    Component.onDestruction: if (open) Fleet.watchers -= 1

    Connections {
        target: Fleet
        function onHostsChanged() {
            if (map.open)
                map.rebuild();
        }
        function onServicesChanged() {
            if (map.open)
                map.rebuild();
        }
        function onPulse(host, color) {
            map.pulses = map.pulses.concat([{ host, color: String(color), t0: Date.now() }]);
        }
        function onDownChanged() {
            const c = Object.assign({}, map.collapses);
            for (const name in Fleet.down)
                if (!c[name])
                    c[name] = Date.now();
            for (const name in c)
                if (!Fleet.down[name])
                    delete c[name];
            map.collapses = c;
        }
        function onShowHost(host) {
            if (map.screenName !== "" && map.screenName !== Hyprland.focusedMonitor?.name)
                return;
            map.selected = host;
            map.open = true;
        }
    }

    Timer {
        interval: 16
        running: map.open
        repeat: true
        onTriggered: {
            map.step();
            canvas.requestPaint();
        }
    }

    Column {
        spacing: 8

        Item {
            id: sky
            width: map.w
            height: map.h

            Rectangle {
                anchors.fill: parent
                radius: Theme.radius - 4
                gradient: Gradient {
                    GradientStop { position: 0; color: Theme.crust }
                    GradientStop { position: 1; color: Theme.base }
                }
            }
            // Under the nodes: a click on empty sky deselects.
            MouseArea {
                anchors.fill: parent
                onClicked: map.selected = ""
            }

            // Background stars.
            Repeater {
                model: 80
                delegate: Rectangle {
                    x: Math.random() * map.w
                    y: Math.random() * map.h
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

            // Links, traffic, pulses, activity rings, collapses.
            Canvas {
                id: canvas
                anchors.fill: parent
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const now = Date.now();
                    const self = "h:" + map.selfName;
                    const sx = map.nx(self), sy = map.ny(self);
                    const t = map.time;

                    // Service links.
                    ctx.lineWidth = 1;
                    for (const [a, b] of map.edges) {
                        const nb = map.nodes[b];
                        if (!nb || nb.kind !== "svc")
                            continue;
                        ctx.globalAlpha = map.related(b) ? 0.35 : 0.08;
                        ctx.strokeStyle = nb.svc.up ? Theme.green : Theme.red;
                        ctx.beginPath();
                        ctx.moveTo(map.nx(a), map.ny(a));
                        ctx.lineTo(nb.x, nb.y);
                        ctx.stroke();
                    }

                    for (const hh of Fleet.hosts) {
                        if (hh.self)
                            continue;
                        const id = "h:" + hh.name;
                        const px = map.nx(id), py = map.ny(id);
                        const col = String(Fleet.health(hh));
                        const rel = map.related(id);
                        const hot = map.focus === hh.name;

                        // Host link: width from latency, dashed when relayed.
                        ctx.strokeStyle = hh.online ? col : String(Theme.surface1);
                        ctx.globalAlpha = !rel ? 0.1 : hh.online ? (hot ? 0.85 : 0.45) : 0.25;
                        ctx.lineWidth = hh.online ? map.linkWidth(hh.name) + (hot ? 0.8 : 0) : 1;
                        ctx.setLineDash(hh.online && !hh.direct ? [5, 4] : []);
                        ctx.beginPath();
                        ctx.moveTo(sx, sy);
                        ctx.lineTo(px, py);
                        ctx.stroke();
                        ctx.setLineDash([]);

                        // Latency at the middle of the link.
                        const ms = Fleet.pings[hh.name]?.ms;
                        if (hh.online && ms != null && rel) {
                            ctx.globalAlpha = hot ? 0.95 : 0.55;
                            ctx.fillStyle = String(Theme.subtext0);
                            ctx.font = "10px '" + Theme.font + "'";
                            ctx.textAlign = "center";
                            ctx.fillText(Math.round(ms) + " ms", (sx + px) / 2, (sy + py) / 2 - 5);
                        }

                        // Traffic: more, and faster, particles (log scale).
                        if (hh.online && hh.rate >= 64 && rel) {
                            const level = Math.min(1, Math.log10(hh.rate) / 7);
                            const n = 1 + Math.round(level * 5);
                            ctx.globalAlpha = 0.9;
                            ctx.fillStyle = col;
                            for (let k = 0; k < n; k++) {
                                const f = (t * (0.4 + level * 1.6) + k / n) % 1;
                                ctx.beginPath();
                                ctx.arc(sx + (px - sx) * f, sy + (py - sy) * f, 1.5 + level * 1.5, 0, 2 * Math.PI);
                                ctx.fill();
                            }
                        }

                        // Load gauges, from the top clockwise: CPU outside, memory inside.
                        const mt = Fleet.metrics[hh.name];
                        if (mt && hh.online) {
                            const gauge = (rad, v, w) => {
                                if (v === null || v === undefined)
                                    return;
                                ctx.globalAlpha = rel ? 0.25 : 0.08;
                                ctx.strokeStyle = String(Theme.overlay0);
                                ctx.lineWidth = w;
                                ctx.beginPath();
                                ctx.arc(px, py, rad, 0, 2 * Math.PI);
                                ctx.stroke();
                                ctx.globalAlpha = rel ? 0.95 : 0.3;
                                ctx.strokeStyle = String(map.levelColor(v));
                                ctx.beginPath();
                                ctx.arc(px, py, rad, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * Math.max(0.02, v));
                                ctx.stroke();
                            };
                            gauge(17, mt.cpu, 2.5);
                            gauge(13.5, mt.mem, 1.5);
                        }

                        // Activity around the star.
                        const r = 22;
                        for (const b of Fleet.busy(hh.name)) {
                            ctx.globalAlpha = rel ? 0.9 : 0.2;
                            if (b.kind === "ollama") {
                                // A thinking ring: faster just after an answer.
                                const sp = b.hot ? 3 : 0.8;
                                ctx.strokeStyle = String(Theme.mauve);
                                ctx.lineWidth = 2;
                                for (let k = 0; k < 3; k++) {
                                    const a0 = t * sp + k * 2.094;
                                    ctx.beginPath();
                                    ctx.arc(px, py, r + 2, a0, a0 + 1.2);
                                    ctx.stroke();
                                }
                            } else if (b.kind === "stream") {
                                // A comet per stream, with a tail.
                                const a0 = t * (b.hot ? 1.6 : 0.3) + b.text.length;
                                for (let k = 0; k < 8; k++) {
                                    ctx.globalAlpha = (rel ? 0.9 : 0.2) * (1 - k / 8);
                                    ctx.fillStyle = String(Theme.peach);
                                    ctx.beginPath();
                                    ctx.arc(px + (r + 8) * Math.cos(a0 - k * 0.09), py + (r + 8) * Math.sin(a0 - k * 0.09), 3 - k * 0.3, 0, 2 * Math.PI);
                                    ctx.fill();
                                }
                            } else if (b.kind === "download") {
                                // Particles falling in.
                                ctx.fillStyle = String(Theme.teal);
                                for (let k = 0; k < 6; k++) {
                                    const f = (t * 0.7 + k / 6) % 1;
                                    const a0 = k * 1.047 + 0.3;
                                    const d = r + 22 * (1 - f);
                                    ctx.globalAlpha = (rel ? 0.9 : 0.2) * f;
                                    ctx.beginPath();
                                    ctx.arc(px + d * Math.cos(a0), py + d * Math.sin(a0), 2, 0, 2 * Math.PI);
                                    ctx.fill();
                                }
                            }
                        }

                        // Collapse: a ring falling into the star.
                        const c0 = map.collapses[hh.name];
                        if (c0 && now - c0 < 1600) {
                            const f = (now - c0) / 1600;
                            ctx.globalAlpha = 1 - f;
                            ctx.strokeStyle = String(Theme.red);
                            ctx.lineWidth = 3 * (1 - f) + 0.5;
                            ctx.beginPath();
                            ctx.arc(px, py, 70 * (1 - f) + 4, 0, 2 * Math.PI);
                            ctx.stroke();
                        }
                    }

                    // Pulses: a light from the host to this machine, a ripple at both ends.
                    const live = [];
                    for (const p of map.pulses) {
                        const f = (now - p.t0) / 1400;
                        if (f >= 1)
                            continue;
                        live.push(p);
                        const id = "h:" + p.host;
                        const px = map.nodes[id] ? map.nx(id) : sx, py = map.nodes[id] ? map.ny(id) : sy;
                        ctx.fillStyle = p.color;
                        ctx.strokeStyle = p.color;
                        if (f < 0.35) {
                            const g = f / 0.35;
                            ctx.globalAlpha = 1 - g;
                            ctx.lineWidth = 2;
                            ctx.beginPath();
                            ctx.arc(px, py, 10 + 30 * g, 0, 2 * Math.PI);
                            ctx.stroke();
                        }
                        const g = Math.min(1, Math.max(0, (f - 0.1) / 0.7));
                        const e = g * g * (3 - 2 * g);
                        for (let k = 0; k < 6; k++) {
                            const q = Math.max(0, e - k * 0.03);
                            ctx.globalAlpha = (1 - k / 6) * (f < 0.85 ? 1 : (1 - f) / 0.15);
                            ctx.beginPath();
                            ctx.arc(px + (sx - px) * q, py + (sy - py) * q, 4 - k * 0.5, 0, 2 * Math.PI);
                            ctx.fill();
                        }
                        if (f > 0.8) {
                            const r2 = (f - 0.8) / 0.2;
                            ctx.globalAlpha = 1 - r2;
                            ctx.lineWidth = 2;
                            ctx.beginPath();
                            ctx.arc(sx, sy, 16 + 26 * r2, 0, 2 * Math.PI);
                            ctx.stroke();
                        }
                    }
                    if (live.length !== map.pulses.length)
                        map.pulses = live;
                }
            }

            // Service nodes: small, named on hover, open on click.
            Repeater {
                model: Object.values(map.nodes).filter(n => n.kind === "svc").map(n => n.id)
                delegate: Item {
                    id: moon
                    required property string modelData
                    readonly property var n: map.nodes[modelData]
                    readonly property bool hot: grab.containsMouse || map.dragId === modelData
                    x: (map.tick, map.nx(modelData)) - width / 2
                    y: (map.tick, map.ny(modelData)) - height / 2
                    width: 20
                    height: 20
                    opacity: map.related(modelData) ? 1 : 0.25
                    Behavior on opacity { NumberAnimation { duration: Theme.anim } }

                    Rectangle {
                        anchors.centerIn: parent
                        width: moon.hot ? 10 : 7
                        height: width
                        radius: width / 2
                        color: moon.n?.svc.up ? Theme.green : Theme.red
                        Behavior on width { NumberAnimation { duration: Theme.anim } }
                    }
                    Text {
                        visible: moon.hot || map.focus === moon.n?.host
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.bottom
                        anchors.topMargin: -3
                        text: moon.n?.svc.name ?? ""
                        color: moon.hot ? Theme.text : Theme.subtext0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 3
                    }
                    MouseArea {
                        id: grab
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: map.dragId !== "" ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                        preventStealing: true
                        property point start
                        property bool moved: false
                        onPressed: mouse => {
                            start = Qt.point(mouse.x, mouse.y);
                            moved = false;
                        }
                        onPositionChanged: mouse => {
                            if (!pressed)
                                return;
                            if (!moved && Math.hypot(mouse.x - start.x, mouse.y - start.y) > 4) {
                                moved = true;
                                map.dragId = moon.modelData;
                            }
                            if (moved) {
                                const p = mapToItem(sky, mouse.x, mouse.y);
                                moon.n.x = Math.max(10, Math.min(map.w - 10, p.x));
                                moon.n.y = Math.max(10, Math.min(map.h - 10, p.y));
                            }
                        }
                        onReleased: {
                            map.dragId = "";
                            if (!moved && moon.n?.svc.href) {
                                map.open = false;
                                Run.sh("xdg-open '" + moon.n.svc.href + "'");
                            }
                        }
                    }
                }
            }

            // Host stars.
            Repeater {
                model: Fleet.hosts
                delegate: Item {
                    id: node
                    required property var modelData
                    required property int index
                    readonly property var hh: modelData
                    readonly property string nid: "h:" + hh.name
                    readonly property color c: hh.self ? Theme.mauve : Fleet.health(hh)
                    readonly property int nsvc: Fleet.servicesOf(hh.name).length
                    readonly property real size: hh.self ? 30 : 20 + Math.min(nsvc, 8)
                    readonly property bool collapsed: Fleet.down[hh.name] === true
                    x: (map.tick, map.nx(nid)) - width / 2
                    y: (map.tick, map.ny(nid)) - height / 2
                    width: 90
                    height: 90
                    z: 2
                    opacity: map.related(nid) ? 1 : 0.3
                    Behavior on opacity { NumberAnimation { duration: Theme.anim } }

                    // Halo: breathes while online; this host breathes at its CPU load.
                    Rectangle {
                        anchors.centerIn: parent
                        width: node.size * 2.2
                        height: width
                        radius: width / 2
                        color: node.c
                        opacity: 0.12
                        visible: node.hh.online
                        SequentialAnimation on scale {
                            running: map.open && node.hh.online
                            loops: Animation.Infinite
                            NumberAnimation { from: 0.8; to: 1.15; duration: node.hh.self ? 1800 - 1400 * Stats.cpu : 1600; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 1.15; to: 0.8; duration: node.hh.self ? 1800 - 1400 * Stats.cpu : 1600; easing.type: Easing.InOutSine }
                        }
                    }
                    Rectangle {
                        id: star
                        anchors.centerIn: parent
                        width: node.size
                        height: width
                        radius: width / 2
                        color: node.hh.online ? node.c : "transparent"
                        border.width: node.hh.online ? 0 : 1.5
                        border.color: node.c
                        scale: (node.collapsed ? 0.6 : 1) * (area.containsMouse || map.selected === node.hh.name ? 1.2 : 1)
                        Behavior on scale { NumberAnimation { duration: 900; easing.type: Easing.OutBack } }

                        Text {
                            anchors.centerIn: parent
                            visible: node.hh.self
                            text: Math.round(Stats.cpu * 100)
                            color: Theme.crust
                            font.family: Theme.font
                            font.pixelSize: 10
                            font.bold: true
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.verticalCenter
                        anchors.topMargin: node.size / 2 + 8
                        text: node.hh.name
                        color: node.hh.online ? Theme.text : Theme.overlay0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 1
                        font.bold: node.hh.self || map.focus === node.hh.name
                    }

                    MouseArea {
                        id: area
                        anchors.centerIn: parent
                        width: node.size + 20
                        height: width
                        hoverEnabled: true
                        preventStealing: true
                        cursorShape: map.dragId !== "" ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                        property point start
                        property bool moved: false
                        onContainsMouseChanged: map.hovered = containsMouse ? node.hh.name : (map.hovered === node.hh.name ? "" : map.hovered)
                        onPressed: mouse => {
                            start = Qt.point(mouse.x, mouse.y);
                            moved = false;
                        }
                        onPositionChanged: mouse => {
                            if (!pressed)
                                return;
                            if (!moved && Math.hypot(mouse.x - start.x, mouse.y - start.y) > 4) {
                                moved = true;
                                map.dragId = node.nid;
                            }
                            if (moved) {
                                const p = mapToItem(sky, mouse.x, mouse.y);
                                const n = map.nodes[node.nid];
                                n.x = Math.max(20, Math.min(map.w - 20, p.x));
                                n.y = Math.max(20, Math.min(map.h - 20, p.y));
                            }
                        }
                        onReleased: {
                            map.dragId = "";
                            if (!moved)
                                map.selected = map.selected === node.hh.name ? "" : node.hh.name;
                        }
                    }
                }
            }

            Text {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 8
                text: "drag the stars"
                color: Theme.overlay0
                opacity: 0.6
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 3
            }
        }

        // Details of the hovered or selected host, or the latest events.
        Rectangle {
            id: details
            width: map.w
            height: (map.focusHost === null ? eventsCol.implicitHeight : detailCol.implicitHeight) + 16
            Behavior on height { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
            radius: Theme.radius - 4
            color: Qt.alpha(Theme.mantle, 0.9)
            border.width: 1
            border.color: Theme.surface0
            clip: true

            Column {
                id: eventsCol
                visible: map.focusHost === null
                x: 10
                y: 8
                width: parent.width - 20
                spacing: 4
                Text {
                    text: Fleet.hosts.filter(h => h.online).length + "/" + Fleet.hosts.length + " hosts online  ·  "
                        + Fleet.services.filter(s => s.up).length + "/" + Fleet.services.length + " services up  ·  click a host for details"
                    color: Theme.subtext0
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize - 1
                }
                Repeater {
                    model: Fleet.events.slice(0, 4)
                    delegate: Text {
                        required property var modelData
                        width: eventsCol.width
                        elide: Text.ElideRight
                        textFormat: Text.StyledText
                        text: "<font color=\"" + modelData.color + "\">" + modelData.icon + "</font>  " + modelData.text
                            + "  <font color=\"" + Theme.overlay0 + "\">· " + modelData.host + " · " + (map.tick, Fleet.ago(modelData.t)) + " ago</font>"
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 2
                    }
                }
            }

            Column {
                id: detailCol
                visible: map.focusHost !== null
                x: 10
                y: 8
                width: parent.width - 20
                spacing: 6

                Row {
                    width: parent.width
                    Text {
                        width: parent.width - askButton.width - (unitsButton.visible ? unitsButton.width : 0)
                        anchors.verticalCenter: parent.verticalCenter
                        readonly property var hh: map.focusHost
                        text: !hh ? "" : "<b>" + hh.name + "</b>  " + hh.ip + "  ·  "
                            + (hh.self ? "this machine, CPU " + Math.round(Stats.cpu * 100) + "%"
                               : hh.online ? map.linkText(hh) + ", " + Fleet.human(hh.rate)
                               : "offline, seen " + Fleet.ago(hh.lastSeen) + " ago")
                        textFormat: Text.StyledText
                        elide: Text.ElideRight
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 1
                    }
                    BarButton {
                        id: unitsButton
                        visible: map.focusHost !== null && !map.focusHost.self && map.focusHost.online
                        implicitHeight: 22
                        text: "\u{f0493}  Services"
                        color: map.unitsOpen ? Theme.crust : Theme.blue
                        background: map.unitsOpen ? Theme.blue : Theme.surface0
                        fontScale: 0.9
                        onLeftClicked: {
                            map.unitsOpen = !map.unitsOpen;
                            if (map.unitsOpen)
                                map.listUnits();
                        }
                    }
                    BarButton {
                        id: askButton
                        visible: map.focusHost !== null && !map.focusHost.self
                        implicitHeight: 22
                        text: "\u{f06a9}  Ask athena"
                        color: Theme.mauve
                        background: Theme.surface0
                        fontScale: 0.9
                        onLeftClicked: map.askAthena(map.focusHost)
                    }
                }
                // Load, memory, disks: from its node-exporter, if it has one.
                Column {
                    id: gauges
                    readonly property var mt: map.focusHost ? Fleet.metrics[map.focusHost.name] ?? null : null
                    visible: mt !== null
                    width: parent.width
                    spacing: 4
                    component Gauge: Row {
                        id: g
                        required property string label
                        required property var value
                        property string extra: ""
                        spacing: 8
                        Text {
                            width: 90
                            elide: Text.ElideRight
                            anchors.verticalCenter: parent.verticalCenter
                            text: g.label
                            color: Theme.subtext0
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 2
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 140
                            height: 5
                            radius: 2.5
                            color: Theme.surface1
                            Rectangle {
                                width: parent.width * Math.min(1, g.value ?? 0)
                                height: parent.height
                                radius: 2.5
                                color: map.levelColor(g.value ?? 0)
                                Behavior on width { NumberAnimation { duration: 600 } }
                            }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: map.pct(g.value) + (g.extra ? "  " + g.extra : "")
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 2
                        }
                    }
                    Gauge {
                        label: "\u{f0ee0} CPU"
                        value: gauges.mt?.cpu ?? null
                        extra: gauges.mt ? "load " + gauges.mt.load : ""
                    }
                    Gauge {
                        label: "\u{f035b} RAM"
                        value: gauges.mt?.mem ?? null
                    }
                    Repeater {
                        model: gauges.mt?.disks ?? []
                        delegate: Gauge {
                            required property var modelData
                            label: "\u{f02ca} " + modelData.mount
                            value: modelData.used
                            extra: "of " + map.size(modelData.size)
                        }
                    }
                    Text {
                        text: (gauges.mt?.temp ? "\u{f050f} " + Math.round(gauges.mt.temp) + " °C   " : "")
                            + (gauges.mt ? "\u{f0954} up " + Fleet.ago(Date.now() - gauges.mt.uptime * 1000) : "")
                        color: (gauges.mt?.temp ?? 0) > 80 ? Theme.red : Theme.subtext0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 2
                    }
                }
                Repeater {
                    model: map.focusHost ? Fleet.busy(map.focusHost.name) : []
                    delegate: Text {
                        required property var modelData
                        width: detailCol.width
                        elide: Text.ElideRight
                        text: modelData.text
                        color: modelData.kind === "ollama" ? Theme.mauve : modelData.kind === "stream" ? Theme.peach : Theme.teal
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 2
                    }
                }
                Flow {
                    width: parent.width
                    spacing: 4
                    Repeater {
                        model: map.focusHost ? Fleet.servicesOf(map.focusHost.name) : []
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

                // Its systemd services: restart, logs.
                Column {
                    visible: map.unitsOpen && map.focusHost !== null && !map.focusHost.self
                    width: parent.width
                    spacing: 2
                    Text {
                        visible: map.units.length === 0 || map.unitMsg !== ""
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: map.unitMsg !== "" ? map.unitMsg : unitList.running ? "Asking " + map.unitsHost + "…" : "No service found."
                        color: map.unitMsg.endsWith("restarted.") ? Theme.green : map.unitMsg !== "" ? Theme.red : Theme.overlay0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 2
                    }
                    Flickable {
                        width: parent.width
                        height: Math.min(unitCol.implicitHeight, 190)
                        contentHeight: unitCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        Column {
                            id: unitCol
                            width: parent.width
                            Repeater {
                                model: map.units
                                delegate: MouseArea {
                                    id: urow
                                    required property var modelData
                                    readonly property var u: modelData
                                    readonly property bool failed: u.active === "failed" || (u.result !== "" && u.result !== "success")
                                    width: unitCol.width
                                    height: 24
                                    hoverEnabled: true
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 5
                                        color: urow.containsMouse || map.logUnit === urow.u.unit ? Theme.surface0 : "transparent"
                                    }
                                    Text {
                                        x: 6
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width - 6 - ubtns.width - 8
                                        elide: Text.ElideRight
                                        textFormat: Text.StyledText
                                        text: "<font color=\"" + (urow.failed ? Theme.red : urow.u.active === "active" ? Theme.green : Theme.overlay0) + "\">●</font>  "
                                            + urow.u.unit.replace(/\.service$/, "") + "  <font color=\"" + Theme.overlay0 + "\">"
                                            + (urow.failed ? "failed (" + (urow.u.result || urow.u.sub) + ")" : urow.u.sub) + "</font>"
                                        color: Theme.text
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontSize - 2
                                    }
                                    Row {
                                        id: ubtns
                                        anchors.right: parent.right
                                        anchors.rightMargin: 4
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 2
                                        opacity: urow.containsMouse || map.busyUnit === urow.u.unit || map.logUnit === urow.u.unit ? 1 : 0.35
                                        BarButton {
                                            implicitHeight: 20
                                            padding: 5
                                            fontScale: 0.85
                                            text: map.busyUnit === urow.u.unit ? "\u{f0450}" : "\u{f0450}  Restart"
                                            color: Theme.peach
                                            tooltip: ""
                                            onLeftClicked: if (map.busyUnit === "") map.restartUnit(urow.u.unit)
                                        }
                                        BarButton {
                                            implicitHeight: 20
                                            padding: 5
                                            fontScale: 0.85
                                            text: "\u{f0219}  Logs"
                                            color: map.logUnit === urow.u.unit ? Theme.crust : Theme.blue
                                            background: map.logUnit === urow.u.unit ? Theme.blue : "transparent"
                                            tooltip: ""
                                            onLeftClicked: map.showLogs(urow.u.unit)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    // The logs of the one picked, newest at the bottom.
                    Rectangle {
                        visible: map.logUnit !== ""
                        width: parent.width
                        height: 200
                        radius: 6
                        color: Theme.crust
                        Flickable {
                            id: logView
                            anchors.fill: parent
                            anchors.margins: 8
                            contentHeight: logBody.implicitHeight
                            contentWidth: width
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            onContentHeightChanged: contentY = Math.max(0, contentHeight - height)
                            TextEdit {
                                id: logBody
                                width: logView.width
                                readOnly: true
                                selectByMouse: true
                                text: map.logText
                                wrapMode: TextEdit.WrapAnywhere
                                color: Theme.subtext0
                                selectionColor: Theme.surface2
                                font.family: "monospace"
                                font.pixelSize: Theme.fontSize - 3
                            }
                        }
                    }
                }
            }
        }
    }
}
