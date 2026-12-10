pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// The tailnet's state, shared by the constellation (FleetMap.qml) and its
// miniature in the bar (FleetDots.qml): hosts from `tailscale status`, their
// services from Feeds.fleet, live activity (scripts/fleet-activity.sh), link
// latency (scripts/fleet-ping.sh), load, memory and disks (scripts/fleet-metrics.sh),
// recent events, and alerts when a server or a service goes down or a disk fills. Everything polls faster while the map is open.
Singleton {
    id: fleet

    property int watchers: 0            // open maps
    readonly property bool watching: watchers > 0
    property var hosts: []              // { name, ip, online, lastSeen, direct, rate, self }
    property var activity: ({})
    property var pings: ({})            // name -> { ms, via }
    property var metrics: ({})          // name -> { cpu, cpus, load, mem, temp, uptime, disks: [{ mount, size, used }] }
    property var events: []             // { host, icon, text, color, t }, newest first
    property var down: ({})             // name -> true while its star has collapsed
    readonly property var services: Feeds.fleet.data.services ?? []

    signal pulse(string host, color color)
    signal showHost(string host)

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
    // What's going on there right now, for the star's activity ring.
    function busy(name) {
        const a = activity;
        const out = [];
        if (a.ollama?.host === name && a.ollama.models.length > 0)
            out.push({ kind: "ollama", text: "Ollama: " + a.ollama.models.map(m => m.name + " (" + (m.vram / 1073741824).toFixed(1) + " GB)").join(", ")
                + (lastUse ? ", last answer " + ago(lastUse) + " ago" : ""), hot: Date.now() - lastUse < 30000 });
        if (a.jellyfin?.host === name)
            for (const s of a.jellyfin.sessions)
                out.push({ kind: "stream", text: (s.paused ? "\u{f03e4} " : "\u{f040a} ") + s.title + " — " + s.user + " on " + s.device, hot: !s.paused });
        if (a.transmission?.host === name && a.transmission.active > 0)
            out.push({ kind: "download", text: "Transmission: " + a.transmission.active + " downloading, " + human(a.transmission.rate), hot: true });
        return out;
    }
    function human(bps) {
        return bps >= 1048576 ? (bps / 1048576).toFixed(1) + " MB/s" : bps >= 1024 ? Math.round(bps / 1024) + " kB/s" : Math.round(bps) + " B/s";
    }
    function ago(t) {
        const d = (Date.now() - (typeof t === "number" ? t : Date.parse(t))) / 1000;
        return d < 60 ? Math.max(1, Math.round(d)) + " s" : d < 3600 ? Math.round(d / 60) + " min" : d < 172800 ? Math.round(d / 3600) + " h" : Math.round(d / 86400) + " days";
    }

    function event(host, icon, text, color) {
        events = [{ host, icon, text, color, t: Date.now() }].concat(events).slice(0, 30);
        pulse(host, color);
    }

    // --- Hosts.
    property var prev: ({})              // name -> { bytes, t }
    property var offlineCount: ({})      // name -> consecutive offline samples
    property bool seeded: false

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
            const old = prev[p.HostName];
            const rate = old && now > old.t ? Math.max(0, (bytes - old.bytes) / (now - old.t)) : 0;
            next[p.HostName] = { bytes, t: now };
            list.push({ name: p.HostName, ip: p.TailscaleIPs?.[0] ?? "", online: p.Online, lastSeen: p.LastSeen, direct: (p.CurAddr ?? "") !== "", rate, self: false });
        }
        prev = next;
        watchHosts(list);
        hosts = [list[0]].concat(list.slice(1).sort((a, b) => (b.online - a.online) || a.name.localeCompare(b.name)));
    }

    // A server (a host with services on Homepage) offline twice in a row
    // alerts; desktops and laptops come and go, so they only get an event.
    function watchHosts(list) {
        const counts = Object.assign({}, offlineCount);
        const d = Object.assign({}, down);
        for (const h of list) {
            if (h.self)
                continue;
            const server = servicesOf(h.name).length > 0;
            const was = hosts.find(x => x.name === h.name);
            // Already offline when first seen: no news, and not "down".
            counts[h.name] = h.online ? 0 : !seeded || !was ? 99 : (counts[h.name] ?? 0) + 1;
            if (!seeded || !was)
                continue;
            if (counts[h.name] === 2 && !d[h.name]) {
                d[h.name] = true;
                event(h.name, "\u{f0156}", h.name + " went offline", Theme.red);
                if (server)
                    alert(h.name, h.name + " is offline", "Not answering on the tailnet.", "critical");
            } else if (h.online && d[h.name]) {
                delete d[h.name];
                event(h.name, "\u{f012c}", h.name + " is back", Theme.green);
                if (server)
                    alert(h.name, h.name + " is back online", "", "low");
            } else if (h.online && !was.online) {
                event(h.name, "\u{f012c}", h.name + " came online", Theme.green);
            }
        }
        offlineCount = counts;
        down = d;
        seeded = true;
    }

    Process {
        id: ts
        command: ["tailscale", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: fleet.parse(text)
        }
    }
    Timer {
        interval: fleet.watching ? 2000 : 20000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: ts.running = true
    }

    // --- Services: a service down on two refreshes in a row alerts.
    property var svcDown: ({})           // "group/name" -> samples down
    property bool svcSeeded: false
    Connections {
        target: Feeds.fleet
        function onDataChanged() {
            const list = fleet.services;
            if (list.length === 0)
                return;
            const counts = Object.assign({}, fleet.svcDown);
            for (const s of list) {
                const key = s.group + "/" + s.name;
                const before = counts[key] ?? 0;
                // Down from the start isn't news.
                counts[key] = s.up ? 0 : fleet.svcSeeded ? before + 1 : 99;
                if (!fleet.svcSeeded)
                    continue;
                // An offline host's services are down too: the host says it all.
                const host = fleet.hosts.find(h => h.name === s.group);
                if (host && !host.online)
                    continue;
                if (counts[key] === 2) {
                    fleet.event(s.group, "\u{f0156}", s.name + " is down", Theme.red);
                    fleet.alert(s.group, s.name + " is down", "on " + s.group + ", not answering Homepage's check.", "critical");
                } else if (s.up && before >= 2) {
                    fleet.event(s.group, "\u{f012c}", s.name + " is back up", Theme.green);
                    fleet.alert(s.group, s.name + " is back up", "on " + s.group, "low");
                }
            }
            fleet.svcDown = counts;
            fleet.svcSeeded = true;
        }
    }

    // A notification whose "Show" button opens the map on that host.
    component Alert: Process {
        id: al
        required property string host
        onExited: al.destroy(100)
        stdout: SplitParser {
            onRead: line => {
                if (line.trim() === "show")
                    fleet.showHost(al.host);
            }
        }
    }
    Component {
        id: alertProc
        Alert {}
    }
    function alert(host, summary, body, urgency) {
        const p = alertProc.createObject(fleet, {
            host,
            command: ["notify-send", "-a", "Fleet", "-u", urgency, "-A", "show=Show on the map", "\u{f0349} " + summary, body]
        });
        p.running = true;
    }

    // --- Activity, and the events it implies.
    property real lastUse: 0
    property var lastActivity: null
    Process {
        id: act
        command: [Run.scripts + "fleet-activity.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                let a;
                try {
                    a = JSON.parse(text);
                } catch (e) {
                    return;
                }
                const old = fleet.lastActivity;
                // expires_at moves on each request; a model loaded by the
                // request (none in the last sample) counts too.
                if (a.ollama?.used) {
                    if (old?.ollama && a.ollama.used !== old.ollama.used) {
                        fleet.lastUse = Date.now();
                        fleet.event(a.ollama.host, "\u{f06a9}", "Ollama answered", Theme.mauve);
                    }
                }
                if (old?.jellyfin && a.jellyfin) {
                    for (const s of a.jellyfin.sessions)
                        if (!old.jellyfin.sessions.some(o => o.title === s.title && o.user === s.user))
                            fleet.event(a.jellyfin.host, "\u{f040a}", s.user + " started " + s.title, Theme.peach);
                }
                if (old?.transmission && a.transmission) {
                    for (const n of a.transmission.done)
                        if (!old.transmission.done.includes(n))
                            fleet.event(a.transmission.host, "\u{f01da}", "Downloaded " + n, Theme.teal);
                }
                if (old?.backup?.last && a.backup?.last && a.backup.last !== old.backup.last)
                    fleet.event(a.backup.host, "\u{f0c87}", "Backup snapshot saved", Theme.blue);
                fleet.lastActivity = a;
                fleet.activity = a;
            }
        }
    }
    Timer {
        interval: fleet.watching ? 5000 : 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: act.running = true
    }

    // --- Load, memory, disks (node-exporter, metricsEnable hosts).
    property var cpuPrev: ({})          // name -> { idle, total }
    property var diskWarned: ({})       // "host:mount" -> true once over 90 %
    Process {
        id: met
        command: [Run.scripts + "fleet-metrics.sh"].concat(fleet.hosts.filter(h => !h.self && h.online).map(h => h.name))
        stdout: StdioCollector {
            onStreamFinished: {
                let m;
                try {
                    m = JSON.parse(text);
                } catch (e) {
                    return;
                }
                const prev = fleet.cpuPrev;
                const next = {};
                for (const name in m) {
                    const x = m[name];
                    const p = prev[name];
                    const dt = p ? x.total - p.total : 0;
                    x.cpu = dt > 0 ? Math.max(0, Math.min(1, 1 - (x.idle - p.idle) / dt)) : (fleet.metrics[name]?.cpu ?? null);
                    next[name] = { idle: x.idle, total: x.total };
                    for (const d of x.disks) {
                        const key = name + ":" + d.mount;
                        if (d.used > 0.9 && !fleet.diskWarned[key]) {
                            fleet.diskWarned[key] = true;
                            fleet.event(name, "\u{f02ca}", d.mount + " is " + Math.round(d.used * 100) + " % full", Theme.red);
                        } else if (d.used < 0.85) {
                            delete fleet.diskWarned[key];
                        }
                    }
                }
                fleet.cpuPrev = next;
                fleet.metrics = m;
            }
        }
    }
    Timer {
        interval: fleet.watching ? 3000 : 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (fleet.hosts.length > 1) met.running = true
    }

    // --- Latency, only while someone looks.
    Process {
        id: ping
        command: [Run.scripts + "fleet-ping.sh"].concat(fleet.hosts.filter(h => !h.self && h.online).map(h => h.name))
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    fleet.pings = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
    Timer {
        interval: 10000
        running: fleet.watching
        repeat: true
        triggeredOnStart: true
        onTriggered: if (fleet.hosts.length > 1) ping.running = true
    }
    // Services too (Feeds.fleet polls every minute by itself).
    Timer {
        interval: 10000
        running: fleet.watching
        repeat: true
        triggeredOnStart: true
        onTriggered: Feeds.fleet.refresh()
    }

    IpcHandler {
        target: "fleet"
        // Fakes an event, to see a pulse: `qs ipc call fleet test athena`.
        function test(host: string): void {
            fleet.event(host, "\u{f0e7}", "Test pulse", Theme.yellow);
        }
        function open(host: string): void {
            fleet.showHost(host);
        }
        // Fakes a service going down, without touching it: `qs ipc call
        // fleet down mnemosyne Jellyfin`. The next real check (within a
        // minute) finds it up and announces it back.
        function down(host: string, service: string): void {
            const counts = Object.assign({}, fleet.svcDown);
            counts[host + "/" + service] = 2;
            fleet.svcDown = counts;
            fleet.event(host, "\u{f0156}", service + " is down", Theme.red);
            fleet.alert(host, service + " is down (test)", "on " + host + ", simulated by `qs ipc call fleet down`.", "critical");
        }
    }
}
