// Login screen (quickshellGreeterEnable, common/greeter.nix): greetd runs it in
// cage as the greeter user. It looks like the lock screen (dotfiles/quickshell/
// Lock.qml): the wallpaper blurred, the clock, a password pill. The wallpaper
// and colours come from /var/lib/qs-greeter, which hypr/scripts/greeter-sync.sh
// fills from the session (the greeter can't read the home folder); without
// them it uses Catppuccin Mocha. Outside greetd it runs as a demo, to try it
// in a session: `qs -p nixOS/greeter`.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd

ShellRoot {
    id: root

    readonly property string look: Quickshell.env("GREETER_LOOK") || "/var/lib/qs-greeter/"
    readonly property string user: Quickshell.env("GREETER_USER") || "enexolgort"
    // The session greetd starts, e.g. "uwsm start -e -D Hyprland hyprland.desktop".
    readonly property var session: (Quickshell.env("GREETER_SESSION") || "Hyprland").split(" ")
    property var c: ({
            base: "#1e1e2e", mantle: "#181825", crust: "#11111b", surface0: "#313244", surface2: "#585b70",
            text: "#cdd6f4", subtext0: "#a6adc8", mauve: "#cba6f7", red: "#f38ba8", yellow: "#f9e2af", green: "#a6e3a1"
        })
    property string font: "JetBrainsMono Nerd Font"
    property string typed: ""
    property string error: ""
    property string prompt: ""
    property bool busy: false
    property bool launching: false

    function begin() {
        typed = "";
        busy = false;
        if (Greetd.available)
            Greetd.createSession(user);
    }
    function submit() {
        if (busy || launching)
            return;
        error = "";
        busy = true;
        if (Greetd.available) {
            Greetd.respond(typed);
        } else {
            // Demo: anything but "demo" is a wrong password.
            demo.restart();
        }
    }
    function fail(message) {
        error = message;
        busy = false;
        typed = "";
        shaking.restart();
    }

    Component.onCompleted: begin()

    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (error)
                root.error = message;
            else if (responseRequired)
                root.prompt = /password/i.test(message) ? "" : message;
            root.busy = false;
        }
        function onAuthFailure(message) {
            root.fail("Wrong password");
            Greetd.cancelSession();
            root.begin();
        }
        function onReadyToLaunch() {
            root.launching = true;
            Greetd.launch(root.session, [], true);
        }
        function onError(error) {
            root.fail(String(error));
            Greetd.cancelSession();
            root.begin();
        }
    }
    Timer {
        id: demo
        interval: 600
        onTriggered: {
            if (root.typed === "demo") {
                root.launching = true;
                root.busy = false;
            } else {
                root.fail("Wrong password");
            }
        }
    }

    FileView {
        path: root.look + "colors.json"
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text());
                root.c = Object.assign({}, root.c, j.colors ?? {});
                if (j.font)
                    root.font = j.font;
            } catch (e) {}
        }
    }

    // Power: the greeter's session may shut down or reboot (logind).
    Process {
        id: power
    }

    FloatingWindow {
        id: win
        color: root.c.crust
        implicitWidth: 1280
        implicitHeight: 800

        Item {
            id: surface
            anchors.fill: parent
            focus: true

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                    root.submit();
                else if (event.key === Qt.Key_Escape)
                    root.typed = "";
                else if (event.key === Qt.Key_Backspace)
                    root.typed = event.modifiers & Qt.ControlModifier ? "" : root.typed.slice(0, -1);
                else if (event.text !== "" && event.text.charCodeAt(0) >= 32 && !root.busy) {
                    root.typed += event.text;
                    root.error = "";
                } else
                    return;
                event.accepted = true;
            }

            Image {
                id: wall
                anchors.fill: parent
                source: "file://" + root.look + "wallpaper.jpg"
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 1280
                asynchronous: true
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                visible: wall.status === Image.Ready
                source: wall
                blurEnabled: true
                blur: 1
                blurMax: 64
                brightness: -0.18
                saturation: 0.1
            }
            // Without a wallpaper: the theme's own gradient.
            Rectangle {
                anchors.fill: parent
                visible: wall.status !== Image.Ready
                gradient: Gradient {
                    GradientStop { position: 0; color: root.c.base }
                    GradientStop { position: 1; color: root.c.crust }
                }
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha(root.c.crust, 0.15) }
                    GradientStop { position: 1; color: Qt.alpha(root.c.crust, 0.55) }
                }
            }

            SystemClock {
                id: clock
                precision: SystemClock.Seconds
            }

            Column {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -parent.height * 0.08
                spacing: 4
                opacity: root.launching ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: 400 } }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: clock.date.toLocaleDateString(Qt.locale(), "dddd d MMMM").toUpperCase()
                    color: Qt.rgba(1, 1, 1, 0.85)
                    font.family: root.font
                    font.pixelSize: 18
                    font.letterSpacing: 6
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: clock.date.toLocaleTimeString(Qt.locale(), "HH:mm")
                    color: "white"
                    font.family: root.font
                    font.pixelSize: Math.round(surface.height * 0.17)
                    font.weight: Font.Thin
                    font.letterSpacing: -4
                }

                Item { width: 1; height: 24 }

                // Who.
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 12
                    Rectangle {
                        width: 40
                        height: 40
                        radius: 20
                        color: root.c.mauve
                        Text {
                            anchors.centerIn: parent
                            text: root.user.charAt(0).toUpperCase()
                            color: root.c.crust
                            font.family: root.font
                            font.pixelSize: 20
                            font.bold: true
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.user
                        color: "white"
                        font.family: root.font
                        font.pixelSize: 18
                    }
                }

                Item { width: 1; height: 14 }

                // Password pill.
                Rectangle {
                    id: pill
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 340
                    height: 52
                    radius: 26
                    color: Qt.alpha(root.c.base, 0.75)
                    border.width: 2
                    border.color: root.error !== "" ? root.c.red : root.busy ? root.c.yellow : root.typed !== "" ? root.c.mauve : Qt.alpha(root.c.surface2, 0.8)
                    Behavior on border.color { ColorAnimation { duration: 180 } }

                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 40
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        visible: root.typed === "" && !root.busy
                        text: "\u{f033e}  " + (root.error !== "" ? root.error : root.prompt !== "" ? root.prompt : "Type your password")
                        color: root.error !== "" ? root.c.red : root.c.subtext0
                        font.family: root.font
                        font.pixelSize: 14
                    }
                    Row {
                        anchors.centerIn: parent
                        spacing: 8
                        Repeater {
                            model: Math.min(root.typed.length, 20)
                            delegate: Rectangle {
                                width: 10
                                height: 10
                                radius: 5
                                color: root.c.mauve
                                scale: 0
                                Component.onCompleted: scale = 1
                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
                            }
                        }
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: root.busy
                        text: "\u{f0996}"
                        color: root.c.yellow
                        font.family: root.font
                        font.pixelSize: 20
                        RotationAnimation on rotation {
                            running: root.busy
                            loops: Animation.Infinite
                            from: 0
                            to: 360
                            duration: 900
                        }
                    }

                    transform: Translate { id: shake }
                    SequentialAnimation {
                        id: shaking
                        NumberAnimation { target: shake; property: "x"; to: -14; duration: 50 }
                        NumberAnimation { target: shake; property: "x"; to: 12; duration: 70 }
                        NumberAnimation { target: shake; property: "x"; to: -8; duration: 70 }
                        NumberAnimation { target: shake; property: "x"; to: 5; duration: 70 }
                        NumberAnimation { target: shake; property: "x"; to: 0; duration: 60 }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    topPadding: 10
                    visible: !Greetd.available
                    text: "Demo: not under greetd. \"demo\" logs in."
                    color: root.c.yellow
                    font.family: root.font
                    font.pixelSize: 12
                }
            }

            // Starting the session.
            Text {
                anchors.centerIn: parent
                visible: root.launching
                text: "Welcome, " + root.user
                color: "white"
                font.family: root.font
                font.pixelSize: 28
                font.weight: Font.Light
            }

            // Bottom right: reboot, shut down.
            Row {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 24
                spacing: 10
                Repeater {
                    model: [
                        { icon: "\u{f0709}", label: "Restart", cmd: "reboot" },
                        { icon: "\u{f0425}", label: "Shut down", cmd: "poweroff" }
                    ]
                    delegate: MouseArea {
                        id: pw
                        required property var modelData
                        width: 44
                        height: 44
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (Greetd.available) {
                                power.command = ["systemctl", modelData.cmd];
                                power.running = true;
                            }
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: 22
                            color: Qt.alpha(root.c.base, pw.containsMouse ? 0.85 : 0.5)
                            border.width: 1
                            border.color: Qt.alpha("white", 0.2)
                        }
                        Text {
                            anchors.centerIn: parent
                            text: pw.modelData.icon
                            color: pw.modelData.cmd === "poweroff" ? root.c.red : root.c.text
                            font.family: root.font
                            font.pixelSize: 18
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.top
                            anchors.bottomMargin: 6
                            visible: pw.containsMouse
                            text: pw.modelData.label
                            color: "white"
                            font.family: root.font
                            font.pixelSize: 12
                        }
                    }
                }
            }
        }
    }
}
