// The constellation in miniature, in the bar (in place of the fleet count):
// this host in the middle, the others around it in their health's colour,
// hollow when offline. A server that's down blinks red; an event flashes its
// host's dot.
import QtQuick

Canvas {
    id: dots

    property var flashes: ({})     // host -> time
    property bool blink: false
    readonly property bool animating: Object.keys(Fleet.down).length > 0 || Object.keys(flashes).length > 0

    implicitWidth: 40
    implicitHeight: 18

    Connections {
        target: Fleet
        function onPulse(host) {
            const f = Object.assign({}, dots.flashes);
            f[host] = Date.now();
            dots.flashes = f;
        }
        function onHostsChanged() {
            dots.requestPaint();
        }
        function onServicesChanged() {
            dots.requestPaint();
        }
    }
    Connections {
        target: Theme
        function onTextChanged() {
            dots.requestPaint();
        }
    }
    Timer {
        interval: 120
        running: dots.animating
        repeat: true
        onTriggered: {
            dots.blink = !dots.blink;
            const f = Object.assign({}, dots.flashes);
            for (const k in f)
                if (Date.now() - f[k] > 1500)
                    delete f[k];
            if (Object.keys(f).length !== Object.keys(dots.flashes).length)
                dots.flashes = f;
            dots.requestPaint();
        }
    }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const cx = width / 2, cy = height / 2;
        const peers = Fleet.hosts.slice(1);
        const n = Math.max(1, peers.length);
        ctx.lineWidth = 1;
        peers.forEach((h, i) => {
            const a = -Math.PI / 2 + 2 * Math.PI * i / n;
            const x = cx + 14 * Math.cos(a), y = cy + 6.5 * Math.sin(a);
            const down = Fleet.down[h.name] === true;
            const flash = flashes[h.name] !== undefined;
            const col = String(down ? Theme.red : Fleet.health(h));
            ctx.globalAlpha = h.online ? 0.35 : 0.15;
            ctx.strokeStyle = col;
            ctx.beginPath();
            ctx.moveTo(cx, cy);
            ctx.lineTo(x, y);
            ctx.stroke();
            ctx.globalAlpha = down ? (blink ? 1 : 0.2) : 1;
            ctx.beginPath();
            ctx.arc(x, y, flash ? 3.4 : 2.1, 0, 2 * Math.PI);
            if (h.online || down) {
                ctx.fillStyle = flash && blink ? String(Theme.text) : col;
                ctx.fill();
            } else {
                ctx.stroke();
            }
        });
        ctx.globalAlpha = 1;
        ctx.fillStyle = String(Theme.mauve);
        ctx.beginPath();
        ctx.arc(cx, cy, 3, 0, 2 * Math.PI);
        ctx.fill();
    }
}
