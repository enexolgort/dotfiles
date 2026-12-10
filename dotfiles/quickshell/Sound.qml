pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower

// Event sounds from KDE's Ocean theme (common/desktop.nix). Silent while
// live, so nothing leaks into the stream.
Singleton {
    id: sound
    readonly property string dir: "/run/current-system/sw/share/sounds/ocean/stereo/"
    property real last: 0

    function play(name) {
        if (Notifs.stream)
            return;
        Quickshell.execDetached(["pw-play", "--volume", "0.5", dir + name + ".oga"]);
    }
    // For events that fire in bursts (a volume key held down, notifications
    // sent together).
    function tick(name) {
        const now = Date.now();
        if (now - last < 120)
            return;
        last = now;
        play(name);
    }

    // The bar starts at login with the power state already known: only
    // changes after that are sounded.
    property bool ready: false
    Timer {
        interval: 3000
        running: true
        onTriggered: sound.ready = true
    }
    Connections {
        target: UPower
        function onOnBatteryChanged() {
            if (sound.ready)
                sound.play(UPower.onBattery ? "power-unplug" : "power-plug");
        }
    }
}
