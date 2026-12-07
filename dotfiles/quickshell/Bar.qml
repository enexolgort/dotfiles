// One bar per screen: left (workspaces, stats), centre (shortcuts, clock,
// weather, now playing), right (OBS pill, status pill), and the backup
// heartbeat along the bottom edge.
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
    implicitHeight: Theme.barHeight + 13
    exclusiveZone: implicitHeight
    color: "transparent"
    WlrLayershell.namespace: "quickshell-bar"

    BackupPulse {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 10
        anchors.rightMargin: 10
    }

    Pill {
        anchors.left: parent.left
        anchors.leftMargin: 6
        anchors.top: parent.top
        anchors.topMargin: 3

        Workspaces {}
        SysStats {}
        Dashboard {
            screenName: bar.screen?.name ?? ""
        }
    }

    Pill {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 3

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
        JellyfinShelf {}
        MediaIsland {}
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: 6
        anchors.top: parent.top
        anchors.topMargin: 3
        spacing: 6

        ObsPill {}

        Pill {
            BarButton {
                text: (Notifs.dnd ? "\u{f009b}" : Notifs.stream ? "\u{f0567}" : "\u{f009a}") + (Notifs.count > 0 ? " " + Notifs.count : "")
                color: Notifs.dnd ? Theme.overlay0 : Notifs.stream ? Theme.red : Notifs.count > 0 ? Theme.mauve : Theme.subtext0
                tooltip: (Notifs.count > 0 ? Notifs.count + " notifications" : "No notifications")
                    + (Notifs.dnd ? " · do not disturb" : Notifs.stream ? " · live: only Twitch and OBS pop up" : "")
                    + "\nClick: open · Right-click: do not disturb"
                onLeftClicked: Notifs.drawer = !Notifs.drawer
                onRightClicked: Notifs.dnd = !Notifs.dnd
            }
            VaultInbox {}
            BarButton {
                id: fleetButton
                visible: Feeds.fleet.text !== ""
                implicitWidth: fleetDots.implicitWidth + 12
                tooltip: fleetMap.open ? "" : Feeds.fleet.text + " services up\n\n" + Feeds.fleet.tooltip + "\n\nClick: constellation · Middle-click: Homepage · Right-click: refresh"
                onLeftClicked: fleetMap.open = !fleetMap.open
                onMiddleClicked: Run.sh("xdg-open http://mnemosyne:8082")
                onRightClicked: Feeds.fleet.refresh()

                FleetDots {
                    id: fleetDots
                    anchors.centerIn: parent
                    scale: fleetButton.containsMouse ? 1.12 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutBack } }
                }
                FleetMap {
                    id: fleetMap
                    target: fleetButton
                    screenName: bar.screen?.name ?? ""
                }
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
