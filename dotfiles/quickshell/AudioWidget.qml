// Volume. Scroll: ±5% (with the OSD, Osd.qml), right-click: mute, click: the
// mixer: output and input with a device switcher each, then one slider per
// app playing or recording sound.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Pipewire

BarButton {
    id: audio
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? true
    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio)
    readonly property var sinks: nodes.filter(n => n.isSink && !n.isStream)
    readonly property var sources: nodes.filter(n => !n.isSink && !n.isStream && !n.name.endsWith(".monitor"))
    // Tracking a node loads its properties, so what gets tracked must not
    // depend on them: a loop there crashes Quickshell's PipeWire code.
    readonly property var streamNodes: nodes.filter(n => n.isStream)
    // What the mixer shows: playback streams, then recording ones; not
    // pavucontrol's own peak meters.
    readonly property var streams: streamNodes.filter(n => (n.properties["application.name"] ?? "") !== "PulseAudio Volume Control")
        .sort((a, b) => recording(a) - recording(b))

    PwObjectTracker {
        objects: [audio.sink, audio.source]
    }
    // App streams only while the mixer is open.
    PwObjectTracker {
        objects: popup.open ? audio.streamNodes : []
    }

    text: muted ? "\u{f075f} Muted" : (volume > 0.66 ? "\u{f057e}" : volume > 0.33 ? "\u{f0580}" : "\u{f057f}") + " " + Math.round(volume * 100) + "%"
    color: muted ? Theme.overlay0 : Theme.peach
    tooltip: popup.open ? "" : (sink?.description ?? "No output") + "\nClick: mixer · Right-click: mute · Scroll: volume"
    padding: 6
    onLeftClicked: popup.open = !popup.open
    onRightClicked: if (sink?.audio) sink.audio.muted = !sink.audio.muted
    onScrolled: delta => Run.sh("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%" + (delta > 0 ? "+" : "-"))

    // A stream's isSink says which way it connects, not whether it records.
    function recording(n) {
        return (n.properties["media.class"] ?? "").startsWith("Stream/Input");
    }
    function label(n) {
        return n.nickname || n.description || n.name;
    }

    // Devices to switch to, the current one highlighted.
    component Devices: Flow {
        id: dev
        required property var list
        required property var current
        required property color accent
        property bool input: false
        width: parent.width
        spacing: 4
        visible: list.length > 1
        Repeater {
            model: dev.list
            delegate: BarButton {
                required property var modelData
                readonly property bool on: modelData === dev.current
                implicitHeight: 22
                padding: 7
                fontScale: 0.85
                text: audio.label(modelData)
                color: on ? Theme.crust : Theme.subtext0
                background: on ? dev.accent : Theme.surface0
                tooltip: on ? "" : "Switch to " + (modelData.description || modelData.name)
                onLeftClicked: {
                    if (dev.input)
                        Pipewire.preferredDefaultAudioSource = modelData;
                    else
                        Pipewire.preferredDefaultAudioSink = modelData;
                }
            }
        }
    }
    component Heading: Text {
        color: Theme.subtext0
        font.family: Theme.font
        font.pixelSize: Theme.fontSize - 2
        font.bold: true
        font.letterSpacing: 2
    }

    PopupPanel {
        id: popup
        target: audio

        Column {
            spacing: 10
            width: 340

            VolumeSlider {
                width: parent.width
                node: audio.sink
                icon: "\u{f057e}"
                mutedIcon: "\u{f075f}"
                accent: Theme.peach
            }
            Devices {
                list: audio.sinks
                current: audio.sink
                accent: Theme.peach
            }
            Item { width: 1; height: 2 }
            VolumeSlider {
                width: parent.width
                node: audio.source
                icon: "\u{f036c}"
                mutedIcon: "\u{f036d}"
                accent: Theme.green
            }
            Devices {
                list: audio.sources
                current: audio.source
                accent: Theme.green
                input: true
            }

            Heading {
                visible: audio.streams.length > 0
                topPadding: 6
                text: "APPS"
            }
            Repeater {
                model: audio.streams
                delegate: Row {
                    id: app
                    required property var modelData
                    readonly property var n: modelData
                    readonly property string appName: n.properties["application.name"] ?? audio.label(n)
                    readonly property string media: n.properties["media.name"] ?? ""
                    readonly property string iconName: n.properties["application.icon-name"] ?? (n.properties["application.process.binary"] ?? appName).toLowerCase()
                    readonly property bool recording: audio.recording(n)
                    readonly property real vol: n.audio?.volume ?? 0
                    readonly property bool muted: n.audio?.muted ?? false
                    width: parent.width
                    spacing: 10

                    // The app's icon; a click mutes it.
                    MouseArea {
                        width: 30
                        height: 30
                        anchors.verticalCenter: parent.verticalCenter
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (app.n.audio) app.n.audio.muted = !app.muted
                        IconImage {
                            anchors.centerIn: parent
                            implicitSize: 26
                            opacity: app.muted ? 0.35 : 1
                            source: Quickshell.iconPath(app.iconName, app.recording ? "audio-input-microphone" : "audio-volume-high")
                        }
                        Text {
                            visible: app.muted
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            text: "\u{f075f}"
                            color: Theme.red
                            font.family: Theme.font
                            font.pixelSize: 12
                        }
                    }
                    Column {
                        width: parent.width - 30 - 10 - 40 - 10
                        spacing: 4
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            textFormat: Text.StyledText
                            text: (app.recording ? "<font color=\"" + Theme.red + "\">\u{f036c}</font> " : "") + "<b>" + app.appName + "</b>"
                                + (app.media !== "" && app.media !== app.appName ? "  <font color=\"" + Theme.overlay0 + "\">" + app.media + "</font>" : "")
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 1
                        }
                        Item {
                            width: parent.width
                            height: 14
                            Rectangle {
                                id: track
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 5
                                radius: 2.5
                                color: Theme.surface1
                                Rectangle {
                                    width: track.width * Math.min(1, app.vol)
                                    height: parent.height
                                    radius: 2.5
                                    color: app.muted ? Theme.overlay0 : app.recording ? Theme.green : Theme.blue
                                }
                                Rectangle {
                                    x: track.width * Math.min(1, app.vol) - width / 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: slide.pressed ? 14 : 11
                                    height: width
                                    radius: width / 2
                                    color: Theme.text
                                }
                            }
                            MouseArea {
                                id: slide
                                anchors.fill: parent
                                anchors.margins: -4
                                cursorShape: Qt.PointingHandCursor
                                function set(x) {
                                    if (app.n.audio)
                                        app.n.audio.volume = Math.max(0, Math.min(1, (x - 4) / track.width));
                                }
                                onPressed: mouse => set(mouse.x)
                                onPositionChanged: mouse => {
                                    if (pressed)
                                        set(mouse.x);
                                }
                                onWheel: wheel => {
                                    if (app.n.audio)
                                        app.n.audio.volume = Math.max(0, Math.min(1, app.vol + (wheel.angleDelta.y > 0 ? 0.05 : -0.05)));
                                }
                            }
                        }
                    }
                    Text {
                        width: 40
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.round(app.vol * 100) + "%"
                        color: Theme.subtext0
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 1
                    }
                }
            }
            Text {
                visible: audio.streams.length === 0
                text: "No app is playing sound."
                color: Theme.overlay0
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 1
            }

            // In an Item: BarButton centres itself vertically in its parent.
            Item {
                width: parent.width
                height: pavu.implicitHeight
                BarButton {
                    id: pavu
                    text: "\u{f0493}  pavucontrol"
                    color: Theme.subtext0
                    onLeftClicked: {
                        popup.open = false;
                        Run.sh("pavucontrol");
                    }
                }
            }
        }
    }
}
