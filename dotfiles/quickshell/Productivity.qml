pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// State for the productivity dashboard (Dashboard.qml): tasks with optional
// reminders ("call the bank @18:00"), a Pomodoro timer with focus time per
// day, and launch counts from the app launcher (Menu.qml) for quick access.
// Saved to ~/.local/state/quickshell/productivity.json, so a reload keeps a
// running timer.
Singleton {
    id: prod

    property bool open: false
    property var tasks: []          // { id, text, done, created, doneAt, at, notified }
    property var focusDays: ({})    // "YYYY-MM-DD" -> seconds of focus
    property var usage: ({})        // desktop entry id -> { n, last }
    // Pomodoro: phase is "focus", "short" or "long"; endsAt while running,
    // remaining while paused.
    property string phase: "focus"
    property bool running: false
    property real endsAt: 0
    property real remaining: focusLen
    property int cycle: 0           // focus sessions finished in this round of four
    property real now: Date.now()

    readonly property int focusLen: 25 * 60000
    readonly property int shortLen: 5 * 60000
    readonly property int longLen: 15 * 60000
    readonly property real left: running ? Math.max(0, endsAt - now) : remaining
    readonly property real length: phase === "focus" ? focusLen : phase === "short" ? shortLen : longLen
    readonly property var pending: tasks.filter(t => !t.done)
    readonly property var doneToday: tasks.filter(t => t.done && sameDay(t.doneAt, now))
    readonly property int focusToday: focusDays[dayKey(now)] ?? 0
    readonly property var topApps: Object.keys(usage)
        .map(id => ({ id, score: usage[id].n * Math.pow(0.5, (now - usage[id].last) / (14 * 86400000)) }))
        .sort((a, b) => b.score - a.score)
        .map(x => DesktopEntries.byId(x.id))
        .filter(e => e)
        .slice(0, 8)

    function dayKey(t) {
        const d = new Date(t);
        return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0");
    }
    function sameDay(a, b) {
        return a && dayKey(a) === dayKey(b);
    }
    function clock(ms) {
        const s = Math.ceil(ms / 1000);
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
    function duration(sec) {
        const m = Math.round(sec / 60);
        return m < 60 ? m + " min" : Math.floor(m / 60) + " h " + String(m % 60).padStart(2, "0");
    }

    // --- Tasks. "@HH:MM" at the end sets a reminder: today, or tomorrow if
    // that time has passed.
    function add(text) {
        text = text.trim();
        if (text === "")
            return;
        let at = 0;
        const m = text.match(/\s*@(\d{1,2})[:h](\d{2})\s*$/);
        if (m) {
            const d = new Date();
            d.setHours(+m[1], +m[2], 0, 0);
            if (d.getTime() <= Date.now())
                d.setDate(d.getDate() + 1);
            at = d.getTime();
            text = text.slice(0, m.index).trim();
        }
        tasks = tasks.concat([{ id: Date.now() + "-" + Math.floor(Math.random() * 1000), text, done: false, created: Date.now(), doneAt: 0, at, notified: false }]);
        save();
    }
    function update(id, change) {
        tasks = tasks.map(t => t.id === id ? Object.assign({}, t, change) : t);
        save();
    }
    function toggle(id) {
        const t = tasks.find(x => x.id === id);
        if (t)
            update(id, { done: !t.done, doneAt: t.done ? 0 : Date.now() });
    }
    function remove(id) {
        tasks = tasks.filter(t => t.id !== id);
        save();
    }
    function snooze(id, minutes) {
        update(id, { at: Date.now() + minutes * 60000, notified: false });
    }

    // --- Pomodoro.
    function start() {
        if (running)
            return;
        endsAt = Date.now() + remaining;
        running = true;
        save();
    }
    function pause() {
        if (!running)
            return;
        remaining = Math.max(0, endsAt - Date.now());
        running = false;
        save();
    }
    function toggleTimer() {
        running ? pause() : start();
    }
    function reset() {
        running = false;
        remaining = length;
        save();
    }
    function setPhase(p) {
        phase = p;
        running = false;
        remaining = length;
    }
    function skip() {
        finish(false);
    }
    // End of a phase: focus leads to a break (long after four), which starts
    // by itself; a break leads back to focus, which waits for you.
    function finish(notify) {
        if (phase === "focus") {
            cycle = (cycle + 1) % 4;
            setPhase(cycle === 0 ? "long" : "short");
            if (notify)
                Quickshell.execDetached(["notify-send", "-a", "Focus", "\u{f0517}  Focus done", "Take " + (phase === "long" ? "15" : "5") + " minutes."]);
            start();
        } else {
            setPhase("focus");
            if (notify)
                Quickshell.execDetached(["notify-send", "-a", "Focus", "\u{f0517}  Break over", "Ready when you are: Super+Shift+K starts the next focus."]);
            save();
        }
    }

    // One clock for everything: the countdown, focus time, reminders.
    property real lastTick: Date.now()
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            const t = Date.now();
            if (prod.running && prod.phase === "focus") {
                const d = Object.assign({}, prod.focusDays);
                const k = prod.dayKey(t);
                d[k] = (d[k] ?? 0) + Math.min(5, (t - prod.lastTick) / 1000);
                prod.focusDays = d;
            }
            prod.lastTick = t;
            prod.now = t;
            if (prod.running && t >= prod.endsAt)
                prod.finish(true);
            for (const task of prod.tasks)
                if (!task.done && task.at && !task.notified && task.at <= t)
                    prod.remind(task);
            // Focus time is saved once a minute.
            if (prod.running && Math.floor(t / 60000) !== Math.floor((t - 1000) / 60000))
                prod.save();
        }
    }

    // A reminder: a notification with Done and Snooze.
    component Reminder: Process {
        id: rp
        required property string taskId
        onExited: rp.destroy(100)
        stdout: SplitParser {
            onRead: line => {
                const a = line.trim();
                if (a === "done")
                    prod.toggle(rp.taskId);
                else if (a === "snooze")
                    prod.snooze(rp.taskId, 10);
            }
        }
    }
    Component {
        id: reminderProc
        Reminder {}
    }
    function remind(task) {
        update(task.id, { notified: true });
        const p = reminderProc.createObject(prod, {
            taskId: task.id,
            command: ["notify-send", "-a", "Reminder", "-u", "critical", "-A", "done=Done", "-A", "snooze=Snooze 10 min", "\u{f0020}  " + task.text, "Reminder for " + new Date(task.at).toLocaleTimeString(Qt.locale(), "HH:mm")]
        });
        p.running = true;
    }

    // --- Quick access: Menu.qml calls this on every launch.
    function launched(id) {
        const u = Object.assign({}, usage);
        u[id] = { n: (u[id]?.n ?? 0) + 1, last: Date.now() };
        usage = u;
        save();
    }

    // --- Storage.
    property bool loaded: false
    function save() {
        if (!loaded)
            return;
        // Done tasks are kept a week, focus time two months.
        const days = {};
        for (const k in focusDays)
            if (Date.now() - Date.parse(k) < 60 * 86400000)
                days[k] = focusDays[k];
        file.setText(JSON.stringify({
            tasks: tasks.filter(t => !t.done || Date.now() - t.doneAt < 7 * 86400000),
            focusDays: days,
            usage,
            timer: { phase, running, endsAt, remaining, cycle }
        }, null, 1));
    }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/state/quickshell/productivity.json"
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text());
                prod.tasks = j.tasks ?? [];
                prod.focusDays = j.focusDays ?? {};
                prod.usage = j.usage ?? {};
                const tm = j.timer ?? {};
                prod.phase = tm.phase ?? "focus";
                prod.cycle = tm.cycle ?? 0;
                prod.remaining = tm.remaining ?? prod.length;
                prod.endsAt = tm.endsAt ?? 0;
                prod.running = tm.running ?? false;
            } catch (e) {}
            prod.loaded = true;
        }
        onLoadFailed: {
            prod.loaded = true;
            Quickshell.execDetached(["mkdir", "-p", Quickshell.env("HOME") + "/.local/state/quickshell"]);
        }
    }

    IpcHandler {
        target: "focus"
        function toggle(): void {
            prod.open = !prod.open;
        }
        function timer(): void {
            prod.toggleTimer();
            Quickshell.execDetached(["qs", "ipc", "call", "osd", "message", "\u{f0517}", prod.running ? (prod.phase === "focus" ? "Focus " : "Break ") + prod.clock(prod.left) : "Paused"]);
        }
        function add(text: string): void {
            prod.add(text);
        }
    }
}
