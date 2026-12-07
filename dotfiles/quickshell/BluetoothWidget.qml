// Bluetooth. Click: device menu, right-click: power on/off.
import QtQuick
import Quickshell.Bluetooth

BarButton {
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var connected: adapter ? adapter.devices.values.filter(d => d.connected) : []
    readonly property var withBattery: connected.filter(d => d.batteryAvailable)

    text: !adapter || !adapter.enabled ? "\u{f00b2}"
        : connected.length === 0 ? "\u{f00af}"
        : "\u{f00b1}" + (withBattery.length ? " " + Math.round(withBattery[0].battery * 100) + "%" : "")
    color: !adapter || !adapter.enabled ? Theme.overlay0 : connected.length ? Theme.lavender : Theme.blue
    tooltip: !adapter ? "No Bluetooth adapter"
        : !adapter.enabled ? "Bluetooth off\nRight-click: turn on"
        : connected.length === 0 ? "No device connected\nClick: devices · Right-click: turn off"
        : connected.map(d => d.name + (d.batteryAvailable ? "  " + Math.round(d.battery * 100) + "%" : "")).join("\n")
    padding: 6
    onLeftClicked: Run.script("bluetooth-menu.sh")
    onRightClicked: if (adapter) adapter.enabled = !adapter.enabled
}
