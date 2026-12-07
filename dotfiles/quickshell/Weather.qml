// The weather on the wallpaper, for Desk.qml: rain streaks, heavier rain with
// the odd lightning flash in a storm, drifting snow, sleet, or fog banks.
// Clear and cloudy skies draw nothing. Animations stop when `running` is false.
pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: weather
    property bool running: true
    readonly property string kind: Sky.kind
    readonly property bool rain: ["rain", "heavy", "storm", "sleet"].includes(kind)
    readonly property bool snow: ["snow", "sleet"].includes(kind)
    readonly property int drops: kind === "rain" ? 70 : kind === "sleet" ? 50 : rain ? 150 : 0
    readonly property int flakes: kind === "snow" ? 110 : kind === "sleet" ? 40 : 0

    // Rain: slanted streaks, faster and denser when heavy.
    Repeater {
        model: weather.drops
        delegate: Rectangle {
            id: drop
            required property int index
            readonly property real speed: (weather.kind === "rain" || weather.kind === "sleet" ? 900 : 620) + Math.random() * 400
            x: Math.random() * weather.width * 1.2 - weather.width * 0.1
            width: 1.5
            height: 18 + Math.random() * 22
            radius: 1
            rotation: 12
            color: Theme.subtext0
            opacity: 0.2 + Math.random() * 0.3
            // Spread over the screen from the start: each falls from its own offset.
            readonly property real offset: Math.random()
            property real t: 0
            y: ((t + offset) % 1) * (weather.height + 100) - 60
            NumberAnimation on t {
                running: weather.running
                loops: Animation.Infinite
                from: 0
                to: 1
                duration: drop.speed * (1 + Math.random())
            }
        }
    }

    // Snow: slow flakes swaying as they fall.
    Repeater {
        model: weather.flakes
        delegate: Rectangle {
            id: flake
            required property int index
            readonly property real x0: Math.random() * weather.width
            readonly property real size: 2 + Math.random() * 4
            width: size
            height: size
            radius: size / 2
            color: "white"
            border.width: 0.5
            border.color: Qt.rgba(0, 0, 0, 0.18)
            opacity: 0.45 + Math.random() * 0.45
            x: x0 + sway * 30
            readonly property real offset: Math.random()
            property real t: 0
            y: ((t + offset) % 1) * (weather.height + 30) - 20
            property real sway: 0
            SequentialAnimation on sway {
                running: weather.running
                loops: Animation.Infinite
                NumberAnimation { to: 1; duration: 1800 + Math.random() * 1500; easing.type: Easing.InOutSine }
                NumberAnimation { to: -1; duration: 1800 + Math.random() * 1500; easing.type: Easing.InOutSine }
            }
            NumberAnimation on t {
                running: weather.running
                loops: Animation.Infinite
                from: 0
                to: 1
                duration: 9000 + Math.random() * 7000
            }
        }
    }

    // Fog: wide soft banks drifting sideways.
    Repeater {
        model: weather.kind === "fog" ? 4 : 0
        delegate: Rectangle {
            required property int index
            y: weather.height * (0.15 + index * 0.2)
            width: weather.width * 1.4
            height: weather.height * 0.35
            radius: height / 2
            opacity: 0.16
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.5; color: Theme.subtext0 }
                GradientStop { position: 1; color: "transparent" }
            }
            SequentialAnimation on x {
                running: weather.running
                loops: Animation.Infinite
                NumberAnimation { from: -weather.width * 0.4; to: 0; duration: 40000 + index * 9000; easing.type: Easing.InOutSine }
                NumberAnimation { from: 0; to: -weather.width * 0.4; duration: 40000 + index * 9000; easing.type: Easing.InOutSine }
            }
        }
    }

    // Lightning: a pale double flash every 8-20 s.
    Rectangle {
        id: flash
        anchors.fill: parent
        color: Theme.text
        opacity: 0
        visible: weather.kind === "storm"
        Timer {
            running: weather.running && weather.kind === "storm"
            repeat: true
            interval: 8000 + Math.random() * 12000
            onTriggered: {
                interval = 8000 + Math.random() * 12000;
                strike.restart();
            }
        }
        SequentialAnimation {
            id: strike
            NumberAnimation { target: flash; property: "opacity"; to: 0.22; duration: 60 }
            NumberAnimation { target: flash; property: "opacity"; to: 0.02; duration: 90 }
            NumberAnimation { target: flash; property: "opacity"; to: 0.16; duration: 50 }
            NumberAnimation { target: flash; property: "opacity"; to: 0; duration: 500 }
        }
    }
}
