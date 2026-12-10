// On-screen display for volume, mic mute and brightness (replaces swayosd).
// Volume and mute show on any PipeWire change; brightness and messages come
// over IPC from scripts/osd.sh and obs-stream.mjs.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire

Scope {
    id: osd

    property string icon: ""
    property string label: ""
    property real value: -1 // 0..1, or -1 for a message without a bar
    property color accent: Theme.peach
    property bool shown: false
    // Startup and config reloads set every PipeWire property once.
    property bool ready: false

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource

    function show(i, l, v, a) {
        if (!ready)
            return;
        icon = i;
        label = l;
        value = v;
        accent = a;
        shown = true;
        hide.restart();
    }

    function showVolume() {
        const a = sink?.audio;
        if (!a)
            return;
        const v = a.volume;
        if (a.muted)
            show("\u{f075f}", "Muted", v, Theme.overlay0);
        else
            show(v > 0.66 ? "\u{f057e}" : v > 0.33 ? "\u{f0580}" : "\u{f057f}", Math.round(v * 100) + "%", v, Theme.peach);
    }

    function showMic() {
        const a = source?.audio;
        if (!a)
            return;
        if (a.muted)
            show("\u{f036d}", "Mic muted", -1, Theme.red);
        else
            show("\u{f036c}", "Mic on", -1, Theme.green);
    }

    PwObjectTracker {
        objects: [osd.sink, osd.source]
    }

    Connections {
        target: osd.sink?.audio ?? null
        function onVolumeChanged() {
            osd.showVolume();
            if (osd.ready)
                Sound.tick("audio-volume-change");
        }
        function onMutedChanged() {
            osd.showVolume();
        }
    }

    Connections {
        target: osd.source?.audio ?? null
        function onMutedChanged() {
            osd.showMic();
        }
    }

    Timer {
        interval: 1500
        running: true
        onTriggered: osd.ready = true
    }

    Timer {
        id: hide
        interval: 1400
        onTriggered: osd.shown = false
    }

    IpcHandler {
        target: "osd"
        // percent: 0-100, as brightnessctl -m prints it.
        function brightness(percent: int): void {
            const v = percent / 100;
            osd.show(v > 0.66 ? "\u{f00e0}" : v > 0.33 ? "\u{f00df}" : "\u{f00de}", percent + "%", v, Theme.yellow);
        }
        // icon: mic, mic-off, or a Nerd Font glyph.
        function message(icon: string, text: string): void {
            const glyphs = { "mic": "\u{f036c}", "mic-off": "\u{f036d}" };
            osd.show(glyphs[icon] ?? icon, text, -1, icon === "mic-off" ? Theme.red : Theme.mauve);
        }
    }

    LazyLoader {
        active: osd.shown || card.opacity > 0

        PanelWindow {
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            anchors.bottom: true
            margins.bottom: Math.round((screen?.height ?? 1000) / 8)
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-osd"
            implicitWidth: 320
            implicitHeight: 64
            color: "transparent"
            // Clicks go through.
            mask: Region {}

            Rectangle {
                anchors.fill: parent
                anchors.margins: 6
                radius: height / 2
                color: Theme.base
                border.color: Theme.surface1
                border.width: 1
                opacity: card.opacity
                scale: 0.9 + 0.1 * card.opacity

                Text {
                    id: glyph
                    anchors.left: parent.left
                    anchors.leftMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26
                    horizontalAlignment: Text.AlignHCenter
                    text: osd.icon
                    color: osd.accent
                    font.family: Theme.font
                    font.pixelSize: 22
                }

                Rectangle {
                    id: track
                    visible: osd.value >= 0
                    anchors.left: glyph.right
                    anchors.leftMargin: 14
                    anchors.right: pct.left
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    height: 8
                    radius: 4
                    color: Theme.surface0

                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, osd.value))
                        height: parent.height
                        radius: parent.radius
                        color: osd.accent
                        Behavior on width {
                            NumberAnimation {
                                duration: 120
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                Text {
                    id: pct
                    anchors.right: parent.right
                    anchors.rightMargin: 20
                    anchors.verticalCenter: parent.verticalCenter
                    width: osd.value >= 0 ? 52 : parent.width - glyph.width - 56
                    horizontalAlignment: osd.value >= 0 ? Text.AlignRight : Text.AlignHCenter
                    text: osd.label
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize + 2
                    font.bold: true
                }
            }
        }
    }

    // Drives the fade outside the loader, so the window stays until it ends.
    Item {
        id: card
        opacity: osd.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.anim
            }
        }
    }
}
