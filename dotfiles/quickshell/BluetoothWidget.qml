// Bluetooth. Click: a card per paired device (battery, one-click connect or
// disconnect), a scan for new ones to pair, and Blueman. Right-click: power.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Bluetooth

BarButton {
    id: bt
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool on: adapter?.enabled ?? false
    readonly property var devices: adapter ? adapter.devices.values : []
    readonly property var connected: devices.filter(d => d.connected)
    readonly property var withBattery: connected.filter(d => d.batteryAvailable)
    // Connected first, then by name.
    readonly property var paired: devices.filter(d => d.paired)
        .sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name))
    readonly property var nearby: devices.filter(d => !d.paired && d.name !== "" && d.name.replace(/[-:]/g, "") !== d.address.replace(/:/g, ""))

    text: !on ? "\u{f00b2}"
        : connected.length === 0 ? "\u{f00af}"
        : "\u{f00b1}" + (withBattery.length ? " " + Math.round(withBattery[0].battery * 100) + "%" : "")
    color: !on ? Theme.overlay0 : connected.length ? Theme.lavender : Theme.blue
    tooltip: popup.open ? "" : !adapter ? "No Bluetooth adapter"
        : !on ? "Bluetooth off\nRight-click: turn on"
        : (connected.length === 0 ? "No device connected" : connected.map(d => d.name + (d.batteryAvailable ? "  " + Math.round(d.battery * 100) + "%" : "")).join("\n"))
            + "\nClick: devices · Right-click: turn off"
    padding: 6
    onLeftClicked: {
        if (adapter)
            popup.open = !popup.open;
        else
            Run.script("bluetooth-menu.sh");
    }
    onRightClicked: if (adapter) adapter.enabled = !adapter.enabled

    // A scan stops with the popup: discovery drains headphones' batteries.
    Connections {
        target: popup
        function onOpenChanged() {
            if (!popup.open && bt.adapter?.discovering)
                bt.adapter.discovering = false;
        }
    }

    function stateText(d) {
        switch (d.state) {
        case BluetoothDeviceState.Connecting:
            return "Connecting…";
        case BluetoothDeviceState.Disconnecting:
            return "Disconnecting…";
        case BluetoothDeviceState.Connected:
            return "Connected";
        }
        return d.pairing ? "Pairing…" : "Not connected";
    }

    PopupPanel {
        id: popup
        target: bt

        Column {
            width: 330
            spacing: 8

            // Adapter: name, scan, power.
            Item {
                width: parent.width
                height: 26
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\u{f00af}  " + (bt.adapter?.name ?? "Bluetooth")
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                    font.bold: true
                }
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    BarButton {
                        visible: bt.on
                        implicitHeight: 24
                        fontScale: 0.9
                        text: bt.adapter?.discovering ? "\u{f0450}  Scanning…" : "\u{f0349}  Scan"
                        color: bt.adapter?.discovering ? Theme.crust : Theme.subtext0
                        background: bt.adapter?.discovering ? Theme.blue : Theme.surface0
                        tooltip: bt.adapter?.discovering ? "Stop looking for devices" : "Look for devices to pair"
                        onLeftClicked: bt.adapter.discovering = !bt.adapter.discovering
                    }
                    // Power switch.
                    MouseArea {
                        width: 40
                        height: 22
                        anchors.verticalCenter: parent.verticalCenter
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bt.adapter.enabled = !bt.on
                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: bt.on ? Theme.blue : Theme.surface1
                            Behavior on color { ColorAnimation { duration: Theme.anim } }
                            Rectangle {
                                width: 16
                                height: 16
                                radius: 8
                                anchors.verticalCenter: parent.verticalCenter
                                x: bt.on ? parent.width - width - 3 : 3
                                color: bt.on ? Theme.crust : Theme.overlay0
                                Behavior on x { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }
            }

            Text {
                visible: !bt.on
                text: "Bluetooth is off."
                color: Theme.overlay0
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 1
            }

            // Paired devices.
            Repeater {
                model: bt.on ? bt.paired : []
                delegate: MouseArea {
                    id: card
                    required property var modelData
                    readonly property var d: modelData
                    readonly property bool busy: d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting
                    width: parent.width
                    height: 58
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: toggle()
                    function toggle() {
                        if (busy)
                            return;
                        if (d.connected)
                            d.disconnect();
                        else
                            d.connect();
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radius - 4
                        color: card.d.connected ? Qt.alpha(Theme.lavender, card.containsMouse ? 0.22 : 0.14) : card.containsMouse ? Theme.surface1 : Theme.surface0
                        border.width: card.d.connected ? 1 : 0
                        border.color: Qt.alpha(Theme.lavender, 0.5)
                        Behavior on color { ColorAnimation { duration: Theme.anim } }
                    }
                    IconImage {
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 30
                        opacity: card.d.connected ? 1 : 0.5
                        source: Quickshell.iconPath(card.d.icon || "bluetooth", "bluetooth")
                    }
                    Column {
                        x: 54
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - action.width - 20
                        spacing: 4
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: card.d.name
                            color: card.d.connected ? Theme.text : Theme.subtext0
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                            font.bold: card.d.connected
                        }
                        // Battery, when the device reports it; else its state.
                        Row {
                            spacing: 8
                            visible: card.d.connected && card.d.batteryAvailable
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 90
                                height: 6
                                radius: 3
                                color: Theme.surface1
                                Rectangle {
                                    width: parent.width * card.d.battery
                                    height: parent.height
                                    radius: 3
                                    color: card.d.battery <= 0.15 ? Theme.red : card.d.battery <= 0.3 ? Theme.peach : Theme.green
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Math.round(card.d.battery * 100) + "%"
                                color: Theme.subtext0
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 2
                            }
                        }
                        Text {
                            visible: !(card.d.connected && card.d.batteryAvailable)
                            text: bt.stateText(card.d)
                            color: card.busy ? Theme.blue : Theme.overlay0
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 2
                        }
                    }
                    Row {
                        id: action
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        BarButton {
                            visible: card.containsMouse && !card.d.connected
                            implicitHeight: 24
                            text: "\u{f0a7a}"
                            color: Theme.overlay0
                            tooltip: "Forget this device"
                            onLeftClicked: card.d.forget()
                        }
                        BarButton {
                            implicitHeight: 24
                            fontScale: 0.9
                            text: card.busy ? "…" : card.d.connected ? "Disconnect" : "Connect"
                            color: card.d.connected ? Theme.subtext0 : Theme.crust
                            background: card.d.connected ? Theme.surface1 : Theme.lavender
                            onLeftClicked: card.toggle()
                        }
                    }
                }
            }
            Text {
                visible: bt.on && bt.paired.length === 0
                text: "No paired device: Scan to add one."
                color: Theme.overlay0
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 1
            }

            // New devices found by a scan.
            Text {
                visible: bt.on && (bt.adapter?.discovering ?? false)
                topPadding: 4
                text: "NEARBY"
                color: Theme.subtext0
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 2
                font.bold: true
                font.letterSpacing: 2
            }
            Repeater {
                model: bt.on && bt.adapter?.discovering ? bt.nearby : []
                delegate: Item {
                    id: near
                    required property var modelData
                    width: parent.width
                    height: 30
                    IconImage {
                        x: 16
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 20
                        source: Quickshell.iconPath(near.modelData.icon || "bluetooth", "bluetooth")
                    }
                    Text {
                        x: 54
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - pair.width - 16
                        elide: Text.ElideRight
                        text: near.modelData.name
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 1
                    }
                    BarButton {
                        id: pair
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        implicitHeight: 24
                        fontScale: 0.9
                        text: near.modelData.pairing ? "Pairing…" : "Pair"
                        color: Theme.crust
                        background: Theme.blue
                        // Trusted, so it reconnects by itself next time.
                        onLeftClicked: {
                            near.modelData.trusted = true;
                            near.modelData.pair();
                        }
                    }
                }
            }

            Item {
                width: parent.width
                height: blueman.implicitHeight
                BarButton {
                    id: blueman
                    text: "\u{f0493}  Blueman"
                    color: Theme.subtext0
                    onLeftClicked: {
                        popup.open = false;
                        Run.script("bluetooth-menu.sh");
                    }
                }
            }
        }
    }
}
