// Network via NetworkManager. Click: a card for the current connection (signal,
// band, link rate, address; a captive portal or no internet is flagged), then
// the networks around, saved ones first: click to join, a password field opens
// for a new secured one. Right-click: connection editor.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

BarButton {
    id: net
    readonly property var devices: Networking.devices.values
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var wifiDev: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wifi: wifiDev?.connected ? wifiDev : null
    readonly property var wifiNet: wifi ? (wifi.networks.values.find(n => n.connected) ?? null) : null
    readonly property real strength: wifiNet?.signalStrength ?? 0
    // Saved first, then by signal; the current one has its own card.
    readonly property var others: wifiDev ? wifiDev.networks.values.filter(n => !n.connected && n.name !== "")
        .sort((a, b) => (b.known - a.known) || (b.signalStrength - a.signalStrength)) : []
    property string asking: ""      // network whose password field is open
    property var failed: ({})       // name -> why it didn't connect
    property var link: ({})         // nmcli: { freq, rate, chan, ip, gateway }

    function bars(s) {
        return ["\u{f092f}", "\u{f091f}", "\u{f0922}", "\u{f0925}", "\u{f0928}"][Math.min(4, Math.floor(s * 5))];
    }
    function secured(n) {
        return n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe;
    }
    function enterprise(n) {
        return n.security === WifiSecurityType.Wpa2Eap || n.security === WifiSecurityType.WpaEap || n.security === WifiSecurityType.Wpa3SuiteB192;
    }
    function join(n) {
        failed = Object.assign({}, failed, { [n.name]: "" });
        if (n.known || !secured(n)) {
            n.connect();
            asking = "";
        } else if (enterprise(n)) {
            popup.open = false;
            Run.sh("nm-connection-editor");
        } else {
            asking = asking === n.name ? "" : n.name;
        }
    }

    text: wired ? "\u{f0200}" : wifi ? bars(strength) : Networking.wifiEnabled ? "\u{f092e}" : "\u{f05aa}"
    color: wired || wifi ? (Networking.connectivity === NetworkConnectivity.Full || Networking.connectivity === NetworkConnectivity.Unknown ? Theme.sapphire : Theme.peach) : Theme.overlay0
    tooltip: popup.open ? "" : (wired ? "Ethernet · " + wired.name + "\n" + wired.address
        : wifi ? (wifiNet?.name ?? "WiFi") + " (" + Math.round(strength * 100) + "%)\n" + wifi.address + " on " + wifi.name
        : Networking.wifiEnabled ? "Not connected" : "WiFi off") + "\nClick: networks · Right-click: connection editor"
    padding: 6
    onLeftClicked: popup.open = !popup.open
    onRightClicked: Run.sh("nm-connection-editor")

    // Scan only while it's open.
    Binding {
        target: net.wifiDev
        property: "scannerEnabled"
        value: popup.open
        when: net.wifiDev !== null
    }

    Process {
        id: details
        command: ["sh", "-c", 'nmcli -t -f ACTIVE,FREQ,RATE,CHAN dev wifi list --rescan no | grep -m1 "^yes:"; nmcli -t -g IP4.ADDRESS,IP4.GATEWAY dev show "$1"', "sh", net.wifi?.name ?? "wlan0"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const a = (lines[0] ?? "").split(":");
                net.link = { freq: parseInt(a[1]) || 0, rate: a[2] ?? "", chan: a[3] ?? "", ip: (lines[1] ?? "").split(" | ")[0], gateway: lines[2] ?? "" };
            }
        }
    }
    Timer {
        interval: 5000
        running: popup.open && net.wifi !== null
        repeat: true
        triggeredOnStart: true
        onTriggered: details.running = true
    }

    component Switch: MouseArea {
        id: sw
        property bool on
        width: 40
        height: 22
        cursorShape: Qt.PointingHandCursor
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: sw.on ? Theme.sapphire : Theme.surface1
            Behavior on color { ColorAnimation { duration: Theme.anim } }
            Rectangle {
                width: 16
                height: 16
                radius: 8
                anchors.verticalCenter: parent.verticalCenter
                x: sw.on ? parent.width - width - 3 : 3
                color: sw.on ? Theme.crust : Theme.overlay0
                Behavior on x { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
            }
        }
    }

    PopupPanel {
        id: popup
        target: net

        Column {
            width: 340
            spacing: 8

            Item {
                width: parent.width
                height: 26
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\u{f05a9}  WiFi"
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                    font.bold: true
                }
                Switch {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    on: Networking.wifiEnabled
                    onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                }
            }

            // Ethernet, when plugged in.
            Rectangle {
                visible: net.wired !== null
                width: parent.width
                height: 48
                radius: Theme.radius - 4
                color: Qt.alpha(Theme.sapphire, 0.14)
                border.width: 1
                border.color: Qt.alpha(Theme.sapphire, 0.5)
                Text {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.StyledText
                    text: "\u{f0200}  <b>Ethernet</b>  <font color=\"" + Theme.subtext0 + "\">" + (net.wired?.address ?? "")
                        + ((net.wired?.linkSpeed ?? 0) > 0 ? " · " + (net.wired.linkSpeed >= 1000 ? net.wired.linkSpeed / 1000 + " Gbit/s" : net.wired.linkSpeed + " Mbit/s") : "") + "</font>"
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize - 1
                }
            }

            // The current WiFi network.
            Rectangle {
                visible: net.wifiNet !== null
                width: parent.width
                height: cur.implicitHeight + 22
                radius: Theme.radius - 4
                color: Qt.alpha(Theme.sapphire, 0.14)
                border.width: 1
                border.color: Qt.alpha(Theme.sapphire, 0.5)
                Column {
                    id: cur
                    x: 14
                    y: 11
                    width: parent.width - 28
                    spacing: 4
                    Item {
                        width: parent.width
                        height: 26
                        Text {
                            id: curIcon
                            anchors.verticalCenter: parent.verticalCenter
                            text: net.bars(net.strength)
                            color: Theme.sapphire
                            font.family: Theme.font
                            font.pixelSize: 22
                        }
                        Text {
                            anchors.left: curIcon.right
                            anchors.leftMargin: 10
                            anchors.right: curButtons.left
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: net.wifiNet?.name ?? ""
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize + 1
                            font.bold: true
                        }
                        Row {
                            id: curButtons
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            BarButton {
                                implicitHeight: 24
                                text: "\u{f0a7a}"
                                color: Theme.overlay0
                                tooltip: "Forget this network"
                                onLeftClicked: net.wifiNet.forget()
                            }
                            BarButton {
                                implicitHeight: 24
                                fontScale: 0.9
                                text: "Disconnect"
                                color: Theme.subtext0
                                background: Theme.surface1
                                onLeftClicked: net.wifiNet.disconnect()
                            }
                        }
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: Math.round(net.strength * 100) + "% signal"
                            + (net.link.freq ? " · " + (net.link.freq >= 5900 ? "6" : net.link.freq >= 4900 ? "5" : "2.4") + " GHz, channel " + net.link.chan : "")
                            + (net.link.rate ? " · " + net.link.rate : "")
                        color: Theme.subtext0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 2
                    }
                    Text {
                        visible: (net.link.ip ?? "") !== ""
                        text: (net.link.ip ?? "") + (net.link.gateway ? "  ·  router " + net.link.gateway : "")
                        color: Theme.overlay0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 2
                    }
                    // A hotel or train WiFi waiting for its sign-in page.
                    Row {
                        visible: Networking.connectivity === NetworkConnectivity.Portal || Networking.connectivity === NetworkConnectivity.Limited
                        spacing: 8
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Networking.connectivity === NetworkConnectivity.Portal ? "\u{f0026}  Sign-in page needed" : "\u{f0026}  No internet"
                            color: Theme.peach
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 1
                        }
                        BarButton {
                            visible: Networking.connectivity === NetworkConnectivity.Portal
                            implicitHeight: 22
                            fontScale: 0.85
                            text: "Open it"
                            color: Theme.crust
                            background: Theme.peach
                            onLeftClicked: {
                                popup.open = false;
                                Run.sh("xdg-open http://neverssl.com");
                            }
                        }
                    }
                }
            }

            Text {
                visible: !Networking.wifiEnabled
                text: Networking.wifiHardwareEnabled ? "WiFi is off." : "WiFi is blocked by the hardware switch (airplane mode)."
                color: Theme.overlay0
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 1
            }

            // Networks around.
            Text {
                visible: Networking.wifiEnabled
                topPadding: 4
                text: "NETWORKS" + (net.wifiDev?.scannerEnabled ? "  ·  scanning" : "")
                color: Theme.subtext0
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 2
                font.bold: true
                font.letterSpacing: 2
            }
            Flickable {
                visible: Networking.wifiEnabled
                width: parent.width
                height: Math.min(list.implicitHeight, 330)
                contentHeight: list.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: list
                    width: parent.width
                    spacing: 2
                    Repeater {
                        model: Networking.wifiEnabled ? net.others : []
                        delegate: Column {
                            id: row
                            required property var modelData
                            readonly property var n: modelData
                            readonly property bool open: net.asking === n.name
                            readonly property string error: net.failed[n.name] ?? ""
                            width: list.width
                            spacing: 4

                            Connections {
                                target: row.n
                                function onConnectionFailed(reason) {
                                    const why = reason === ConnectionFailReason.NoSecrets ? "Wrong password"
                                        : reason === ConnectionFailReason.WifiAuthTimeout ? "The network didn't answer in time"
                                        : reason === ConnectionFailReason.WifiNetworkLost ? "Out of range" : "Couldn't connect";
                                    net.failed = Object.assign({}, net.failed, { [row.n.name]: why });
                                    if (reason === ConnectionFailReason.NoSecrets && !row.n.known)
                                        net.asking = row.n.name;
                                }
                            }

                            MouseArea {
                                id: line
                                width: parent.width
                                height: 34
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: net.join(row.n)
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 8
                                    color: line.containsMouse || row.open ? Theme.surface0 : "transparent"
                                }
                                Text {
                                    id: sig
                                    x: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: net.bars(row.n.signalStrength)
                                    color: row.n.known ? Theme.sapphire : Theme.subtext0
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSize + 3
                                }
                                Text {
                                    anchors.left: sig.right
                                    anchors.leftMargin: 10
                                    anchors.right: tags.left
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    elide: Text.ElideRight
                                    text: row.n.name
                                    color: Theme.text
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSize - 1
                                }
                                Row {
                                    id: tags
                                    anchors.right: parent.right
                                    anchors.rightMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 8
                                    Text {
                                        visible: row.n.stateChanging || row.n.state === ConnectionState.Connecting
                                        text: "Connecting…"
                                        color: Theme.sapphire
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontSize - 2
                                    }
                                    Text {
                                        visible: row.n.known
                                        text: "Saved"
                                        color: Theme.overlay0
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontSize - 2
                                    }
                                    BarButton {
                                        visible: row.n.known && line.containsMouse
                                        implicitHeight: 20
                                        padding: 4
                                        text: "\u{f0a7a}"
                                        color: Theme.overlay0
                                        tooltip: "Forget"
                                        onLeftClicked: row.n.forget()
                                    }
                                    Text {
                                        text: !net.secured(row.n) ? "" : net.enterprise(row.n) ? "\u{f0306}" : "\u{f033e}"
                                        color: Theme.overlay0
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontSize - 1
                                    }
                                }
                            }
                            Text {
                                visible: row.error !== ""
                                leftPadding: 40
                                text: row.error
                                color: Theme.red
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 2
                            }
                            // Password, for a new secured network.
                            Rectangle {
                                visible: row.open
                                x: 36
                                width: parent.width - 36
                                height: 32
                                radius: 8
                                color: Theme.surface0
                                border.width: 1
                                border.color: Theme.sapphire
                                TextInput {
                                    id: field
                                    anchors.left: parent.left
                                    anchors.right: go.left
                                    anchors.margins: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    echoMode: show.on ? TextInput.Normal : TextInput.Password
                                    color: Theme.text
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSize - 1
                                    clip: true
                                    focus: row.open
                                    onVisibleChanged: if (visible) forceActiveFocus()
                                    onAccepted: go.submit()
                                    Keys.onEscapePressed: net.asking = ""
                                    Text {
                                        visible: field.text === ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Password"
                                        color: Theme.overlay0
                                        font: field.font
                                    }
                                }
                                Row {
                                    id: go
                                    anchors.right: parent.right
                                    anchors.rightMargin: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    function submit() {
                                        if (field.text.length < 8)
                                            return;
                                        row.n.connectWithPsk(field.text);
                                        field.text = "";
                                        net.asking = "";
                                    }
                                    BarButton {
                                        id: show
                                        property bool on: false
                                        implicitHeight: 24
                                        text: on ? "\u{f0209}" : "\u{f0208}"
                                        color: Theme.overlay0
                                        tooltip: on ? "Hide" : "Show"
                                        onLeftClicked: on = !on
                                    }
                                    BarButton {
                                        implicitHeight: 24
                                        fontScale: 0.9
                                        text: "Join"
                                        color: Theme.crust
                                        background: field.text.length >= 8 ? Theme.sapphire : Theme.surface2
                                        onLeftClicked: go.submit()
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Item {
                width: parent.width
                height: editor.implicitHeight
                BarButton {
                    id: editor
                    text: "\u{f0493}  Connection editor"
                    color: Theme.subtext0
                    onLeftClicked: {
                        popup.open = false;
                        Run.sh("nm-connection-editor");
                    }
                }
            }
        }
    }
}
