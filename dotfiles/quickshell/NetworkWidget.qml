// Network via NetworkManager. Click: WiFi picker, right-click: connection editor.
import QtQuick
import Quickshell.Networking

BarButton {
    readonly property var devices: Networking.devices.values
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi && d.connected) ?? null
    readonly property var wifiNet: wifi ? (wifi.networks.values.find(n => n.connected) ?? null) : null
    readonly property real strength: wifiNet?.signalStrength ?? 0

    text: wired ? "\u{f0200}" : wifi ? ["\u{f092f}", "\u{f091f}", "\u{f0922}", "\u{f0925}", "\u{f0928}"][Math.min(4, Math.floor(strength * 5))]
        : Networking.wifiEnabled ? "\u{f092e}" : "\u{f05aa}"
    color: wired || wifi ? Theme.sapphire : Theme.overlay0
    tooltip: wired ? "Ethernet · " + wired.name + "\n" + wired.address
        : wifi ? (wifiNet?.name ?? "WiFi") + " (" + Math.round(strength * 100) + "%)\n" + wifi.address + " on " + wifi.name
        : Networking.wifiEnabled ? "Not connected" : "WiFi off"
    padding: 6
    onLeftClicked: Run.script("wifi-menu.sh")
    onRightClicked: Run.sh("nm-connection-editor")
}
