pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// The notification server (replaces mako): popups (NotifCenter.qml), history
// for the drawer, do not disturb, and stream mode: while live (Obs.isLive) only
// Twitch and OBS pop up, so DMs and mail never show on stream. Hidden ones
// still land in the history.
Singleton {
    id: notifs

    property bool dnd: false
    property bool streamForced: false
    readonly property bool stream: Obs.isLive || streamForced
    property bool drawer: false
    property var popups: []      // Notification objects on screen, newest first
    property var times: ({})     // id -> arrival time
    readonly property var history: server.trackedNotifications.values
    readonly property int count: history.length
    readonly property var streamApps: ["Twitch", "OBS"]

    function pops(n) {
        if (stream)
            return streamApps.includes(n.appName);
        return !dnd || n.urgency === NotificationUrgency.Critical;
    }
    function drop(n) {
        popups = popups.filter(p => p !== n);
    }
    function clear(app) {
        for (const n of history.slice())
            if (app === undefined || n.appName === app)
                n.dismiss();
    }
    // The default action if the app gave one, then close it.
    function activate(n) {
        const a = n.actions.find(x => x.identifier === "default");
        if (a)
            a.invoke();
        else
            n.dismiss();
    }
    function iconFor(n) {
        const i = n.image || n.appIcon || "";
        if (i === "")
            return "";
        if (i.startsWith("/"))
            return "file://" + i;
        if (i.includes("://"))
            return i;
        return Quickshell.iconPath(i, true);
    }
    function ago(n) {
        const s = (Date.now() - (times[n.id] ?? Date.now())) / 1000;
        return s < 60 ? "now" : s < 3600 ? Math.floor(s / 60) + " min" : s < 86400 ? Math.floor(s / 3600) + " h" : Math.floor(s / 86400) + " d";
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        actionsSupported: true
        imageSupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        onNotification: n => {
            n.tracked = true;
            const t = Object.assign({}, notifs.times);
            t[n.id] = Date.now();
            notifs.times = t;
            if (notifs.pops(n) && !notifs.drawer)
                notifs.popups = [n].concat(notifs.popups.filter(p => p.id !== n.id)).slice(0, 5);
        }
    }

    IpcHandler {
        target: "notifs"
        function toggle(): void {
            notifs.drawer = !notifs.drawer;
        }
        function stream(on: bool): void {
            notifs.streamForced = on;
        }
        function dnd(on: bool): void {
            notifs.dnd = on;
        }
        function clear(): void {
            notifs.clear();
        }
    }
}
