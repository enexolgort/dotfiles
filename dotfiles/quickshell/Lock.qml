// Lock screen (replaces hyprlock, which stays as lock.sh's fallback): the
// wallpaper blurred, the big clock, the weather, now playing with controls,
// and a password pill checked by PAM (hyprlock's PAM service). Locking puts
// OBS on its pause scene with the mic muted (obs-stream.mjs lock/unlock).
// hypr/scripts/lock.sh calls `qs ipc call lock lock`. If the shell crashes
// while locked, Hyprland keeps the screen locked; misc:allow_session_lock_restore
// (hyprland.lua) lets a restarted shell or hyprlock take the lock back.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Pam
import Quickshell.Services.Mpris

Scope {
    id: lock

    property bool locked: false
    property string wallpaper: ""
    property string typed: ""
    property string error: ""
    property bool busy: false
    property int shakes: 0
    readonly property MprisPlayer player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values.find(p => (p.trackTitle ?? "") !== "") ?? null

    function lockNow() {
        if (locked)
            return;
        wp.running = true;
        typed = "";
        error = "";
        locked = true;
        Quickshell.execDetached([Run.hyprScripts + "obs-stream.mjs", "lock"]);
    }
    function submit() {
        if (busy || typed === "")
            return;
        busy = true;
        error = "";
        pam.start();
    }

    IpcHandler {
        target: "lock"
        function lock(): void {
            lock.lockNow();
        }
        function isLocked(): bool {
            return lock.locked;
        }
    }

    Process {
        id: wp
        command: ["sh", "-c", "sed -n 's/^[[:space:]]*path[[:space:]]*=[[:space:]]*//p' \"$HOME/.config/hypr/hyprpaper.conf\" | head -n 1"]
        stdout: StdioCollector {
            onStreamFinished: lock.wallpaper = text.trim()
        }
    }

    PamContext {
        id: pam
        config: "hyprlock"
        onResponseRequiredChanged: {
            if (responseRequired) {
                respond(lock.typed);
                lock.typed = "";
            }
        }
        onCompleted: result => {
            lock.busy = false;
            if (result === PamResult.Success) {
                lock.locked = false;
                Quickshell.execDetached([Run.hyprScripts + "obs-stream.mjs", "unlock"]);
                Athena.wake();
            } else {
                lock.error = result === PamResult.MaxTries ? "Too many tries, wait a moment" : "Wrong password";
                lock.shakes++;
            }
        }
        onError: err => {
            lock.busy = false;
            lock.typed = "";
            lock.error = "Couldn't check the password (PAM)";
            lock.shakes++;
        }
    }

    WlSessionLock {
        locked: lock.locked

        WlSessionLockSurface {
            id: surface
            color: "black"

            Item {
                id: face
                anchors.fill: parent
                focus: true
                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: 400 } }

                // Typing goes to one shared buffer, so every screen shows the same dots.
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        lock.submit();
                    else if (event.key === Qt.Key_Escape)
                        lock.typed = "";
                    else if (event.key === Qt.Key_Backspace)
                        lock.typed = event.modifiers & Qt.ControlModifier ? "" : lock.typed.slice(0, -1);
                    else if (event.text !== "" && event.text.charCodeAt(0) >= 32 && !lock.busy) {
                        lock.typed += event.text;
                        lock.error = "";
                    } else
                        return;
                    event.accepted = true;
                }

                Image {
                    id: wall
                    anchors.fill: parent
                    source: lock.wallpaper !== "" ? "file://" + lock.wallpaper : ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 1280
                    asynchronous: true
                    visible: false
                }
                MultiEffect {
                    anchors.fill: parent
                    source: wall
                    blurEnabled: true
                    blur: 1
                    blurMax: 64
                    brightness: -0.18
                    saturation: 0.1
                }
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.alpha(Theme.crust, 0.15) }
                        GradientStop { position: 1; color: Qt.alpha(Theme.crust, 0.55) }
                    }
                }

                SystemClock {
                    id: clock
                    precision: SystemClock.Seconds
                }

                // Top: weather, and the stream note.
                Row {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 28
                    spacing: 18
                    Text {
                        visible: Obs.running && (Obs.isLive || Obs.isRec)
                        text: "\u{f0567}  OBS on pause, mic muted"
                        color: Theme.red
                        font.family: Theme.font
                        font.pixelSize: 15
                        font.bold: true
                    }
                    Text {
                        text: Feeds.weather.text
                        color: "white"
                        font.family: Theme.font
                        font.pixelSize: 15
                    }
                }

                Column {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -parent.height * 0.08
                    spacing: 4

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: clock.date.toLocaleDateString(Qt.locale(), "dddd d MMMM").toUpperCase()
                        color: Qt.rgba(1, 1, 1, 0.85)
                        font.family: Theme.font
                        font.pixelSize: 18
                        font.letterSpacing: 6
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: clock.date.toLocaleTimeString(Qt.locale(), "HH:mm")
                        color: "white"
                        font.family: Theme.font
                        font.pixelSize: Math.round(surface.height * 0.17)
                        font.weight: Font.Thin
                        font.letterSpacing: -4
                    }

                    Item { width: 1; height: 30 }

                    // Password pill.
                    Rectangle {
                        id: pill
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 340
                        height: 52
                        radius: 26
                        color: Qt.alpha(Theme.base, 0.75)
                        border.width: 2
                        border.color: lock.error !== "" ? Theme.red : lock.busy ? Theme.yellow : lock.typed !== "" ? Theme.mauve : Qt.alpha(Theme.surface2, 0.8)
                        Behavior on border.color { ColorAnimation { duration: Theme.anim } }

                        Text {
                            anchors.centerIn: parent
                            visible: lock.typed === "" && !lock.busy
                            text: "\u{f033e}  " + (lock.error !== "" ? lock.error : "Hi " + Quickshell.env("USER") + ", type your password")
                            color: lock.error !== "" ? Theme.red : Theme.subtext0
                            font.family: Theme.font
                            font.pixelSize: 14
                        }
                        Row {
                            anchors.centerIn: parent
                            spacing: 8
                            Repeater {
                                model: Math.min(lock.typed.length, 20)
                                delegate: Rectangle {
                                    width: 10
                                    height: 10
                                    radius: 5
                                    color: Theme.mauve
                                    scale: 0
                                    Component.onCompleted: scale = 1
                                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
                                }
                            }
                        }
                        // Checking.
                        Text {
                            anchors.centerIn: parent
                            visible: lock.busy
                            text: "\u{f0996}"
                            color: Theme.yellow
                            font.family: Theme.font
                            font.pixelSize: 20
                            RotationAnimation on rotation {
                                running: lock.busy
                                loops: Animation.Infinite
                                from: 0
                                to: 360
                                duration: 900
                            }
                        }

                        // Wrong password: shake.
                        transform: Translate { id: shake }
                        SequentialAnimation {
                            id: shaking
                            NumberAnimation { target: shake; property: "x"; to: -14; duration: 50 }
                            NumberAnimation { target: shake; property: "x"; to: 12; duration: 70 }
                            NumberAnimation { target: shake; property: "x"; to: -8; duration: 70 }
                            NumberAnimation { target: shake; property: "x"; to: 5; duration: 70 }
                            NumberAnimation { target: shake; property: "x"; to: 0; duration: 60 }
                        }
                        Connections {
                            target: lock
                            function onShakesChanged() {
                                shaking.restart();
                            }
                        }
                    }
                }

                // Bottom: now playing, with controls.
                Rectangle {
                    visible: lock.player !== null
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 48
                    width: 420
                    height: 76
                    radius: 18
                    color: Qt.alpha(Theme.base, 0.7)

                    ClippingRectangle {
                        id: art
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: 52
                        height: 52
                        radius: 10
                        color: Theme.surface0
                        Image {
                            anchors.fill: parent
                            source: lock.player?.trackArtUrl ?? ""
                            fillMode: Image.PreserveAspectCrop
                            sourceSize.width: 104
                            asynchronous: true
                        }
                    }
                    Column {
                        anchors.left: art.right
                        anchors.leftMargin: 12
                        anchors.right: controls.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: lock.player?.trackTitle ?? ""
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: 14
                            font.bold: true
                        }
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: lock.player?.trackArtist ?? ""
                            color: Theme.subtext0
                            font.family: Theme.font
                            font.pixelSize: 12
                        }
                    }
                    Row {
                        id: controls
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        BarButton {
                            text: "\u{f04ae}"
                            fontScale: 1.4
                            onLeftClicked: lock.player?.previous()
                        }
                        BarButton {
                            text: lock.player?.isPlaying ? "\u{f03e4}" : "\u{f040a}"
                            fontScale: 1.6
                            color: Theme.mauve
                            onLeftClicked: lock.player?.togglePlaying()
                        }
                        BarButton {
                            text: "\u{f04ad}"
                            fontScale: 1.4
                            onLeftClicked: lock.player?.next()
                        }
                    }
                }
            }
        }
    }
}
