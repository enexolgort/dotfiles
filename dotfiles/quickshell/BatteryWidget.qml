// Laptop battery (hidden without one).
import QtQuick
import Quickshell.Services.UPower

BarButton {
    readonly property var dev: UPower.displayDevice
    // UPower reports 0-100; some versions of the binding normalise to 0-1.
    readonly property real pct: dev ? (dev.percentage > 1 ? dev.percentage : dev.percentage * 100) : 0
    readonly property bool charging: dev?.state === UPowerDeviceState.Charging || dev?.state === UPowerDeviceState.FullyCharged
    readonly property string eta: {
        const s = charging ? dev?.timeToFull : dev?.timeToEmpty;
        return s > 0 ? Math.floor(s / 3600) + " h " + Math.round(s % 3600 / 60) + " min" : "";
    }

    visible: dev !== null && dev.isLaptopBattery
    text: (charging ? "\u{f0084}" : ["\u{f007a}", "\u{f007c}", "\u{f007e}", "\u{f12a3}", "\u{f0079}"][Math.min(4, Math.floor(pct / 20))]) + " " + Math.round(pct) + "%"
    color: charging ? Theme.teal : pct <= 10 ? Theme.red : pct <= 25 ? Theme.peach : Theme.green
    tooltip: Math.round(pct) + "%" + (eta ? (charging ? " · full in " : " · ") + eta + (charging ? "" : " left") : "")
        + (UPower.onBattery ? "\nOn battery" : "\nPlugged in")
    padding: 6
}
