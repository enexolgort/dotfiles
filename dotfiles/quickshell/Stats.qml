pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// CPU (with a short history for the graph), memory and CPU temperature.
Singleton {
    id: stats
    property real cpu: 0
    property var cpuHistory: []
    property real mem: 0
    property real memUsedGiB: 0
    property real memTotalGiB: 0
    property real temp: 0
    property var prevIdle: 0
    property var prevTotal: 0

    function parse(out) {
        for (const line of out.split("\n")) {
            const f = line.trim().split(/\s+/);
            if (f[0] === "cpu") {
                const v = f.slice(1).map(Number);
                const idle = v[3] + v[4];
                const total = v.reduce((a, b) => a + b, 0);
                if (prevTotal > 0 && total > prevTotal)
                    cpu = 1 - (idle - prevIdle) / (total - prevTotal);
                prevIdle = idle;
                prevTotal = total;
            } else if (f[0] === "MemTotal:") {
                memTotalGiB = Number(f[1]) / 1048576;
            } else if (f[0] === "MemAvailable:") {
                memUsedGiB = memTotalGiB - Number(f[1]) / 1048576;
            } else if (f[0] === "temp") {
                temp = Number(f[1]) / 1000;
            }
        }
        mem = memTotalGiB > 0 ? memUsedGiB / memTotalGiB : 0;
        cpuHistory = cpuHistory.concat([cpu]).slice(-24);
    }

    // k10temp/coretemp is the CPU package sensor; thermal_zone0 otherwise.
    Process {
        id: proc
        command: ["sh", "-c", "head -1 /proc/stat; grep -E '^(MemTotal|MemAvailable):' /proc/meminfo; "
            + "t=; for h in /sys/class/hwmon/hwmon*; do case $(cat $h/name) in k10temp|coretemp|zenpower) t=$h/temp1_input; break;; esac; done; "
            + "echo temp $(cat ${t:-/sys/class/thermal/thermal_zone0/temp})"]
        stdout: StdioCollector {
            onStreamFinished: stats.parse(text)
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: proc.running = true
    }
}
