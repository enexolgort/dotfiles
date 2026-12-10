// The owl flying over the windows to deliver a line that matters
// (Athena.fly, from Owl.qml when the wallpaper is covered): it leaves its
// perch on the clock, hovers near the top of the screen with the line, then
// flies home. Never over a fullscreen window or while live; at most one
// trip a minute, except for alarms. A click sends it home early.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: flight

    readonly property var screen: Quickshell.screens[0]
    readonly property bool fullscreen: Hyprland.monitorFor(screen)?.activeWorkspace?.hasFullscreen ?? false
    property string text: ""
    property bool alarm: false
    property int serial: 0
    property real last: 0

    Connections {
        target: Athena
        function onFlight(text, alarm) {
            if (flight.fullscreen || Obs.isLive)
                return;
            if (!Athena.flying && !alarm && Date.now() - flight.last < 60000)
                return;
            flight.last = Date.now();
            flight.text = text;
            flight.alarm = alarm;
            flight.serial++;
            Athena.flying = true;
        }
    }
    // Whatever happens to the trip, the owl ends up home.
    Timer {
        running: Athena.flying
        interval: 40000
        onTriggered: Athena.flying = false
    }

    LazyLoader {
        active: Athena.flying

        PanelWindow {
            id: sky
            screen: flight.screen
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "quickshell-owl"
            color: "transparent"
            mask: Region {
                item: bird
            }

            readonly property real homeX: Athena.perch.x
            readonly property real homeY: Athena.perch.y
            readonly property real awayX: Math.round(width * 0.5 - bird.width / 2)
            readonly property real awayY: Theme.barHeight + 70
            property bool hovering: false
            property real fromX: 0
            property real fromY: 0

            Owl {
                id: bird
                puppet: true
                size: Athena.perchSize
                x: sky.homeX
                y: sky.homeY
                onDismissed: {
                    hold.stop();
                    if (!back.running)
                        back.start();
                }
            }

            // Wings: fast while travelling, slow while hovering.
            SequentialAnimation {
                running: true
                loops: Animation.Infinite
                NumberAnimation { target: bird; property: "wingOut"; to: sky.hovering ? 45 : 75; duration: sky.hovering ? 260 : 130; easing.type: Easing.OutQuad }
                NumberAnimation { target: bird; property: "wingOut"; to: sky.hovering ? 10 : 5; duration: sky.hovering ? 300 : 150; easing.type: Easing.InQuad }
            }
            SequentialAnimation {
                running: sky.hovering
                loops: Animation.Infinite
                NumberAnimation { target: bird; property: "hopY"; to: -6; duration: 560; easing.type: Easing.InOutSine }
                NumberAnimation { target: bird; property: "hopY"; to: 0; duration: 560; easing.type: Easing.InOutSine }
            }

            SequentialAnimation {
                id: out
                running: true
                PathAnimation {
                    target: bird
                    duration: 1500
                    easing.type: Easing.InOutCubic
                    path: Path {
                        startX: sky.homeX
                        startY: sky.homeY
                        PathQuad {
                            x: sky.awayX
                            y: sky.awayY
                            controlX: (sky.homeX + sky.awayX) / 2
                            controlY: Math.min(sky.homeY, sky.awayY) - 140
                        }
                    }
                }
                ScriptAction {
                    script: {
                        sky.hovering = true;
                        sky.deliver();
                    }
                }
            }
            function deliver() {
                const ms = flight.alarm ? 10000 : 7000;
                bird.say(flight.text, ms, true);
                hold.interval = ms + 500;
                hold.restart();
            }
            // A new line while it's out: say it and stay a little longer.
            Connections {
                target: flight
                function onSerialChanged() {
                    if (sky.hovering)
                        sky.deliver();
                }
            }
            Timer {
                id: hold
                onTriggered: back.start()
            }

            SequentialAnimation {
                id: back
                ScriptAction {
                    script: {
                        out.stop();
                        sky.hovering = false;
                        bird.line = "";
                        bird.hopY = 0;
                        sky.fromX = bird.x;
                        sky.fromY = bird.y;
                    }
                }
                PathAnimation {
                    target: bird
                    duration: 1400
                    easing.type: Easing.InOutCubic
                    path: Path {
                        startX: sky.fromX
                        startY: sky.fromY
                        PathQuad {
                            x: sky.homeX
                            y: sky.homeY
                            controlX: (sky.fromX + sky.homeX) / 2 + 80
                            controlY: Math.min(sky.fromY, sky.homeY) - 100
                        }
                    }
                }
                ScriptAction {
                    script: Athena.flying = false
                }
            }
        }
    }
}
