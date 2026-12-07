// Volume. Scroll: ±5% (with the OSD, Osd.qml), right-click: mute, click: sliders.
import QtQuick
import Quickshell.Services.Pipewire

BarButton {
    id: audio
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? true

    PwObjectTracker {
        objects: [audio.sink, audio.source]
    }

    text: muted ? "\u{f075f} Muted" : (volume > 0.66 ? "\u{f057e}" : volume > 0.33 ? "\u{f0580}" : "\u{f057f}") + " " + Math.round(volume * 100) + "%"
    color: muted ? Theme.overlay0 : Theme.peach
    tooltip: popup.open ? "" : (sink?.description ?? "No output") + "\nClick: sliders · Right-click: mute · Scroll: volume"
    padding: 6
    onLeftClicked: popup.open = !popup.open
    onRightClicked: if (sink?.audio) sink.audio.muted = !sink.audio.muted
    onScrolled: delta => Run.sh("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%" + (delta > 0 ? "+" : "-"))

    PopupPanel {
        id: popup
        target: audio

        Column {
            spacing: 14
            width: 300

            VolumeSlider {
                width: parent.width
                node: audio.sink
                icon: "\u{f057e}"
                mutedIcon: "\u{f075f}"
                accent: Theme.peach
            }
            VolumeSlider {
                width: parent.width
                node: audio.source
                icon: "\u{f036c}"
                mutedIcon: "\u{f036d}"
                accent: Theme.green
            }
            BarButton {
                text: "\u{f0493}  Mixer"
                color: Theme.subtext0
                onLeftClicked: {
                    popup.open = false;
                    Run.sh("pavucontrol");
                }
            }
        }
    }
}
