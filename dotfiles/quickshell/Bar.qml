// One bar per screen: left (workspaces, stats), centre (shortcuts,
// clock, weather), right (OBS pill, status pill).
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: bar
    required property var modelData
    screen: modelData

    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Theme.barHeight + 6
    exclusiveZone: implicitHeight
    color: "transparent"
    WlrLayershell.namespace: "quickshell-bar"

    Pill {
        anchors.left: parent.left
        anchors.leftMargin: 6
        anchors.verticalCenter: parent.verticalCenter

        Workspaces {}
        SysStats {}
    }

    Pill {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter

        BarButton {
            text: ""
            color: Theme.lavender
            tooltip: "Keyboard shortcuts"
            onLeftClicked: Run.script("keybinds-menu.sh")
        }
        Clock {}
        BarButton {
            visible: Feeds.weather.text !== ""
            text: Feeds.weather.text
            color: Feeds.weather.hasClass("unreachable") ? Theme.red : Theme.sapphire
            tooltip: Feeds.weather.tooltip + "\n\nClick: full forecast · Right-click: refresh"
            onLeftClicked: Run.sh("kitty --title weather --hold " + Run.scripts + "weather.sh --full")
            onRightClicked: Feeds.weather.refresh()
        }
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        ObsPill {}

        Pill {
            BarButton {
                visible: Feeds.fleet.text !== ""
                text: Feeds.fleet.text
                color: Feeds.fleet.hasClass("ok") ? Theme.green
                     : Feeds.fleet.hasClass("degraded") ? Theme.peach : Theme.red
                tooltip: Feeds.fleet.tooltip + "\n\nClick: Homepage · Right-click: refresh"
                onLeftClicked: Run.sh("xdg-open http://mnemosyne:8082")
                onRightClicked: Feeds.fleet.refresh()
            }
            NetworkWidget {}
            BluetoothWidget {}
            AudioWidget {}
            PowerProfileWidget {}
            BatteryWidget {}
            Tray {}
            BarButton {
                text: "⏻"
                color: Theme.red
                fontScale: 1.25
                tooltip: "Power menu"
                onLeftClicked: Run.script("power-menu.sh")
            }
        }
    }
}
