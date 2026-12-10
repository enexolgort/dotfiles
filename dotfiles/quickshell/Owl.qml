// athena's owl, perched on the clock's glass pane (Desk.qml, first screen).
// Drawn in theme colours, it lives off what the shell already knows:
//   alarmed  a fleet host or service is down (Fleet.qml): puffed up, "!"
//   speaking Piper reads the briefing (Athena.qml): beak moves
//   thinking Ask athena or the briefing is waiting on the model: head tilts
//   asleep   00:00–06:00 until clicked: eyes shut, z's
//   hot      CPU at 85 °C or more (Stats.qml): fans itself, sweats
//   focus    a Pomodoro focus session (Productivity.qml): reading glasses
// Music (any MPRIS player) is a layer on top: awake, it puts headphones on,
// half-closes its eyes and bops to the beat (its own cava, only while the
// desktop shows), with notes rising; in focus it just nods along. Music
// keeps it awake at night. It names a new track, at most every 4 minutes.
// Outfits follow the weather (Sky.qml, Feeds.weather): an umbrella in the
// rain, a scarf when cold, sunglasses on a warm clear day; and the season: a
// Santa hat in December, a witch's hat for Halloween, a party hat at New Year
// and on OWL_BIRTHDAY ("MM-DD"), a beanie in the snow.
// Lines that matter (fleet alarms, a new briefing, a break, heat) fly over the
// windows when the wallpaper is covered (OwlFlight.qml). Drop a file, a link
// or text on it to feed it: scripts/owl-feed.py reads it, Ask athena sums it up.
// Its eyes follow the cursor while the desktop is in view, it glances at new
// notifications, stretches on unlock and at the end of a focus session, and
// says a line when the fleet changes. Left click: pet it (and a quip);
// right click: Ask athena. Quiet while live: it only talks when clicked.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

Item {
    id: owl

    // Set by Desk.qml: where the screen is, and whether the desktop shows.
    property real screenX: 0
    property real screenY: 0
    property bool watching: true
    property bool fullscreen: false
    property real size: 120
    // The copy that flies over the windows (OwlFlight.qml): it looks the
    // same but leaves reacting, listening and talking to the perched one.
    property bool puppet: false
    signal dismissed

    opacity: !puppet && Athena.flying ? 0 : 1
    Behavior on opacity { NumberAnimation { duration: 150 } }

    readonly property real s: size / 120
    implicitWidth: 100 * s
    implicitHeight: 120 * s

    // --- Colours, from the theme.
    readonly property color bodyColor: Qt.tint(Theme.surface2, Qt.alpha(Theme.peach, 0.28))
    readonly property color wingColor: Qt.darker(bodyColor, 1.25)
    readonly property color faceColor: Qt.lighter(bodyColor, 1.22)
    readonly property color bellyColor: Qt.tint(Theme.rosewater, Qt.alpha(Theme.surface2, 0.35))
    readonly property color markColor: Qt.alpha(Theme.crust, 0.35)
    readonly property color inkColor: Theme.crust

    // --- Mood.
    readonly property real born: Date.now()
    property real clock: Date.now()
    property real awakeUntil: 0
    readonly property int hour: new Date(clock).getHours()
    readonly property var troubles: Object.keys(Fleet.down).concat(Object.entries(Fleet.svcDown).filter(e => e[1] >= 2 && e[1] < 99).map(e => e[0].split("/").reverse().join(" on ")))
    readonly property bool hot: Stats.temp >= 85
    readonly property bool focusing: Productivity.running && Productivity.phase === "focus"
    readonly property string mood: troubles.length ? "alarmed"
        : Athena.speaking ? "speaking"
        : Athena.thinking ? "thinking"
        : hour < 6 && clock > awakeUntil && !music ? "asleep"
        : hot ? "hot"
        : focusing ? "focus" : "awake"
    readonly property bool asleep: mood === "asleep"

    // --- Outfits.
    readonly property string sky: Sky.kind
    readonly property real temp: Feeds.weather.data.temp ?? 15
    readonly property string birthday: Quickshell.env("OWL_BIRTHDAY") ?? ""
    readonly property string hat: {
        const d = new Date(clock);
        const md = String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0");
        if (md === birthday || md === "12-31" || md === "01-01")
            return "party";
        if (d.getMonth() === 11)
            return "santa";
        if (d.getMonth() === 9 && d.getDate() >= 24)
            return "witch";
        if (sky === "snow" || sky === "sleet" || temp <= 0)
            return "beanie";
        return "";
    }
    readonly property bool umbrella: ["rain", "heavy", "storm", "sleet"].includes(sky)
    readonly property bool scarf: temp <= 6 || sky === "snow"
    readonly property bool shades: sky === "clear" && hour >= 9 && hour < 19 && temp >= 18 && mood === "awake"

    // --- Feeding: something dragged over it, then digested.
    property bool feeding: false
    Process {
        id: digest
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text);
                    if (j.error)
                        owl.say(j.error, 6000, true);
                    else
                        Athena.feed(j.name, j.kind, j.text);
                } catch (e) {
                    owl.say("Hoo. That didn't agree with me.", 5000, true);
                }
            }
        }
    }
    SequentialAnimation {
        id: chomp
        loops: 3
        NumberAnimation { target: owl; property: "beakOpen"; to: 1; duration: 90 }
        NumberAnimation { target: owl; property: "beakOpen"; to: 0; duration: 110 }
    }
    DropArea {
        anchors.fill: parent
        enabled: !owl.puppet
        onEntered: drag => {
            owl.feeding = true;
            owl.beakOpen = 1;
            drag.accept(Qt.CopyAction);
        }
        onExited: {
            owl.feeding = false;
            owl.beakOpen = 0;
        }
        onDropped: drop => {
            owl.feeding = false;
            const what = drop.hasUrls ? drop.urls[0].toString() : drop.hasText ? drop.text : "";
            if (what === "") {
                owl.beakOpen = 0;
                owl.say("Nothing in there to eat.", 4000, true);
                return;
            }
            chomp.restart();
            owl.say("Nom. Reading it…", 4000, true);
            digest.command = ["python3", Quickshell.env("HOME") + "/.config/quickshell/scripts/owl-feed.py", what];
            digest.running = true;
            drop.accept(Qt.CopyAction);
        }
    }

    // --- Music.
    readonly property MprisPlayer player: Mpris.players.values.find(p => p.isPlaying) ?? null
    readonly property bool music: player !== null
    readonly property bool grooving: music && (mood === "awake" || mood === "focus")
    readonly property bool dancing: grooving && mood === "awake"
    property real bassAvg: 0.2
    property real lastBeat: 0
    property int beatSide: 1
    property real bob: 0

    function beat() {
        lastBeat = Date.now();
        beatSide = -beatSide;
        bobAnim.restart();
    }
    NumberAnimation {
        id: bobAnim
        target: owl
        property: "bob"
        from: 1
        to: 0
        duration: 260
        easing.type: Easing.OutQuad
    }
    // A beat: the bass (cava's lowest bars) jumps well over its recent average.
    Process {
        id: cava
        running: owl.grooving && owl.visible && owl.watching && !owl.puppet
        command: ["cava", "-p", Quickshell.env("HOME") + "/.config/quickshell/cava.conf"]
        stdout: SplitParser {
            onRead: line => {
                const bars = line.split(";").filter(x => x !== "").map(x => Number(x) / 100);
                if (bars.length < 4)
                    return;
                const bass = (bars[0] + bars[1] + bars[2] + bars[3]) / 4;
                owl.bassAvg = owl.bassAvg * 0.94 + bass * 0.06;
                if (bass > Math.max(0.2, owl.bassAvg * 1.3) && Date.now() - owl.lastBeat > 250)
                    owl.beat();
            }
        }
    }
    // Quiet passages, or no cava: keep a gentle 110 BPM.
    Timer {
        interval: 545
        repeat: true
        running: owl.grooving && owl.visible
        onTriggered: if (Date.now() - owl.lastBeat > 1500) owl.beat()
    }

    readonly property string track: player ? (player.trackTitle ?? "") : ""
    readonly property string artist: player ? (player.trackArtist ?? "") : ""
    property real lastTrackLine: 0
    onTrackChanged: {
        if (puppet || track === "" || !dancing || Date.now() - lastTrackLine < 4 * 60000)
            return;
        lastTrackLine = Date.now();
        const name = track + (artist ? " by " + artist : "");
        const lines = ["Ooh, " + name + ".", name + ". Good pick.", "Now this: " + name + ".", name + "? My feathers approve."];
        say(lines[Math.floor(Math.random() * lines.length)]);
    }

    Timer {
        interval: 15000
        running: true
        repeat: true
        onTriggered: owl.clock = Date.now()
    }

    // --- Where it looks: -1..1 on each axis.
    property real lookX: 0
    property real lookY: 0
    property real glanceUntil: 0
    property bool hovered: false
    property bool tracking: false

    function lookAt(x, y) {
        const d = Math.hypot(x, y);
        const k = d < 1 ? 0 : Math.min(1, d / 260) / d;
        lookX = x * k;
        lookY = y * k;
    }
    function glance(x, y, ms) {
        glanceUntil = Date.now() + ms;
        lookX = x;
        lookY = y;
    }

    // The cursor, while the owl can be seen: hyprctl gives layout coordinates.
    Process {
        id: cursor
        command: ["hyprctl", "cursorpos", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (Date.now() < owl.glanceUntil || owl.hovered || owl.mood === "thinking")
                    return;
                try {
                    const c = JSON.parse(text);
                    const p = owl.mapToItem(null, owl.width / 2, owl.height * 0.3);
                    owl.lookAt(c.x - owl.screenX - p.x, c.y - owl.screenY - p.y);
                    owl.tracking = true;
                } catch (e) {}
            }
        }
    }
    Timer {
        interval: 160
        repeat: true
        running: owl.visible && owl.watching && !owl.asleep && !owl.puppet
        onRunningChanged: if (!running) owl.tracking = false
        onTriggered: if (!cursor.running) cursor.running = true
    }

    // --- Speech bubble.
    property string line: ""
    function say(text, ms, clicked, urgent, alarm) {
        // Live, it only answers clicks, so nothing pops up on stream by
        // itself; and state restored as the bar starts isn't news.
        if (!clicked && (Obs.isLive || Date.now() - owl.born < 10000))
            return;
        // Covered by windows: fly the line over them instead.
        if (urgent && !owl.watching && !owl.fullscreen && !owl.puppet) {
            const p = owl.mapToItem(null, 0, 0);
            Athena.perch = Qt.point(p.x, p.y);
            Athena.perchSize = owl.size;
            Athena.fly(text, alarm ?? false);
        }
        line = text;
        bubbleTimer.interval = ms ?? 6000;
        bubbleTimer.restart();
    }
    Timer {
        id: bubbleTimer
        onTriggered: owl.line = ""
    }

    function quip() {
        const time = Qt.formatTime(new Date(), "HH:mm");
        switch (mood) {
        case "alarmed":
            return owl.troubles.join(", ") + (owl.troubles.length > 1 ? " are" : " is") + " down. I'm keeping an eye on it.";
        case "speaking":
            return "Shh, I'm reading.";
        case "thinking":
            return "Thinking… give me a moment.";
        case "hot":
            return "Toasty: " + Math.round(Stats.temp) + "°C. Fanning as fast as I can.";
        case "focus":
            return "Shh. " + Math.ceil(Productivity.left / 60000) + " minutes of focus left.";
        }
        if (owl.dancing && owl.track !== "") {
            const name = owl.track + (owl.artist ? " by " + owl.artist : "");
            const songs = ["Shh, this is " + name + ".", name + ". I'm vibing.", "Can't talk, " + name + " is on.", "Turn it up. Owls hear everything anyway."];
            return songs[Math.floor(Math.random() * songs.length)];
        }
        const online = Fleet.hosts.filter(h => h.online).length;
        const focusMin = Math.round((Productivity.focusDays[Qt.formatDate(new Date(), "yyyy-MM-dd")] ?? 0) / 60);
        const lines = ["Hoo.", "Who, me? Just keeping watch.", "Pet accepted. Wisdom +1.", "Right-click me to ask anything.", "I see everything. Mostly the wallpaper."];
        if (online > 0)
            lines.push(online + " hosts on the tailnet, all quiet.");
        if (focusMin > 0)
            lines.push(focusMin + " minutes of focus today. Not bad, for a human.");
        if (owl.hour >= 22)
            lines.push("It's " + time + ". Owls are allowed to be up. You?");
        const first = (Athena.briefing.match(/^[^.!?]*[.!?]/) ?? [""])[0];
        if (first)
            lines.push(first);
        return lines[Math.floor(Math.random() * lines.length)];
    }

    // --- Reactions.
    Connections {
        enabled: !owl.puppet
        target: Athena
        function onWoke() {
            owl.awakeUntil = Date.now() + 2 * 60000;
            owl.clock = Date.now();
            stretch.restart();
            const h = new Date().getHours();
            owl.say(h < 5 ? "Back already? It's the middle of the night." : h < 12 ? "Morning. I kept watch." : h < 18 ? "Welcome back." : "Evening. Nothing burned down while you were away.");
        }
        function onBriefingChanged() {
            if (Athena.briefing !== "" && Date.now() - owl.born > 10000) {
                hop.restart();
                owl.say("Fresh briefing's in, top left.", 6000, false, true);
            }
        }
    }
    property int popupCount: 0
    Connections {
        enabled: !owl.puppet
        target: Notifs
        function onPopupsChanged() {
            if (Notifs.popups.length > owl.popupCount && !owl.asleep) {
                owl.glance(1, -1, 2500);
                perk.restart();
            }
            owl.popupCount = Notifs.popups.length;
        }
    }
    property real lastEvent: Date.now()
    Connections {
        enabled: !owl.puppet
        target: Fleet
        function onEventsChanged() {
            const e = Fleet.events[0];
            if (!e || e.t <= owl.lastEvent)
                return;
            owl.lastEvent = e.t;
            if (e.color === Theme.red) {
                shake.restart();
                owl.say("Hoo! " + e.host + ": " + e.text + ".", 9000, false, true, true);
            } else if (e.color === Theme.green) {
                hop.restart();
                owl.say(e.host + ": " + e.text + ". Phew.", 6000, false, true);
            }
        }
    }
    Connections {
        enabled: !owl.puppet
        target: Productivity
        function onPhaseChanged() {
            if (Productivity.phase === "focus") {
                owl.say("Back to it. I'll keep quiet.", 4000);
            } else {
                stretch.restart();
                owl.say("Break time. Stretch your wings.", 6000, false, true);
            }
        }
    }
    onHotChanged: if (hot && !puppet) say("Toasty in here: " + Math.round(Stats.temp) + "°C.", 6000, false, true)

    // --- Animated state.
    property real blinkLid: 0
    property real tilt: 0
    property real hopY: 0
    property real wingOut: 0
    property real fan: 0
    property real puff: mood === "alarmed" ? 1 : 0
    property real perkUp: 0
    readonly property real tuftUp: Math.max(perkUp, tuftRest)
    property real tuftRest: (mood === "alarmed" || hovered || feeding) ? 1 : 0
    property real beakOpen: 0
    property bool happy: false
    property real breath: 0
    Behavior on puff { NumberAnimation { duration: 400; easing.type: Easing.OutBack } }
    Behavior on tuftRest { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }
    Behavior on lookX { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
    Behavior on lookY { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }

    readonly property real baseLid: asleep ? 1 : mood === "focus" ? 0.42 : mood === "thinking" ? 0.25 : dancing ? 0.35 : 0
    readonly property real lid: Math.max(baseLid, blinkLid)

    SequentialAnimation on breath {
        loops: Animation.Infinite
        running: owl.visible
        NumberAnimation { to: 1; duration: owl.asleep ? 2600 : 1700; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0; duration: owl.asleep ? 2600 : 1700; easing.type: Easing.InOutSine }
    }

    SequentialAnimation {
        id: blink
        NumberAnimation { target: owl; property: "blinkLid"; to: 1; duration: 70 }
        NumberAnimation { target: owl; property: "blinkLid"; to: 0; duration: 110 }
    }
    SequentialAnimation {
        id: tiltAnim
        property real to: 16
        NumberAnimation { target: owl; property: "tilt"; to: tiltAnim.to; duration: 260; easing.type: Easing.OutBack }
        PauseAnimation { duration: 900 }
        NumberAnimation { target: owl; property: "tilt"; to: 0; duration: 300; easing.type: Easing.InOutQuad }
    }
    SequentialAnimation {
        id: hop
        NumberAnimation { target: owl; property: "hopY"; to: -12; duration: 160; easing.type: Easing.OutQuad }
        NumberAnimation { target: owl; property: "hopY"; to: 0; duration: 260; easing.type: Easing.OutBounce }
    }
    SequentialAnimation {
        id: ruffle
        NumberAnimation { target: owl; property: "wingOut"; to: 14; duration: 90 }
        NumberAnimation { target: owl; property: "wingOut"; to: 2; duration: 90 }
        NumberAnimation { target: owl; property: "wingOut"; to: 10; duration: 90 }
        NumberAnimation { target: owl; property: "wingOut"; to: 0; duration: 160 }
    }
    SequentialAnimation {
        id: stretch
        ParallelAnimation {
            NumberAnimation { target: owl; property: "wingOut"; to: 62; duration: 450; easing.type: Easing.OutCubic }
            NumberAnimation { target: owl; property: "hopY"; to: -5; duration: 450 }
        }
        PauseAnimation { duration: 600 }
        ParallelAnimation {
            NumberAnimation { target: owl; property: "wingOut"; to: 0; duration: 400; easing.type: Easing.InOutQuad }
            NumberAnimation { target: owl; property: "hopY"; to: 0; duration: 400 }
        }
        ScriptAction { script: blink.restart() }
    }
    SequentialAnimation {
        id: shake
        loops: 2
        NumberAnimation { target: owl; property: "tilt"; to: -8; duration: 60 }
        NumberAnimation { target: owl; property: "tilt"; to: 8; duration: 90 }
        NumberAnimation { target: owl; property: "tilt"; to: 0; duration: 60 }
    }
    SequentialAnimation {
        id: perk
        NumberAnimation { target: owl; property: "perkUp"; to: 1; duration: 120 }
        PauseAnimation { duration: 1200 }
        NumberAnimation { target: owl; property: "perkUp"; to: 0; duration: 300 }
    }
    SequentialAnimation {
        id: pet
        ScriptAction { script: owl.happy = true }
        ScriptAction { script: hearts.burst() }
        NumberAnimation { target: owl; property: "hopY"; to: -8; duration: 140; easing.type: Easing.OutQuad }
        NumberAnimation { target: owl; property: "hopY"; to: 0; duration: 240; easing.type: Easing.OutBounce }
        PauseAnimation { duration: 1100 }
        ScriptAction { script: owl.happy = false }
    }
    // Head tilting while it thinks, beak while it speaks, a wing fanning when hot.
    SequentialAnimation on tilt {
        running: owl.mood === "thinking"
        loops: Animation.Infinite
        onRunningChanged: if (!running) owl.tilt = 0
        NumberAnimation { to: -14; duration: 700; easing.type: Easing.InOutSine }
        PauseAnimation { duration: 400 }
        NumberAnimation { to: 10; duration: 800; easing.type: Easing.InOutSine }
        PauseAnimation { duration: 500 }
    }
    SequentialAnimation on beakOpen {
        running: owl.mood === "speaking"
        loops: Animation.Infinite
        onRunningChanged: if (!running) owl.beakOpen = 0
        NumberAnimation { to: 1; duration: 110 }
        NumberAnimation { to: 0.2; duration: 130 }
        NumberAnimation { to: 0.8; duration: 90 }
        NumberAnimation { to: 0; duration: 160 }
    }
    SequentialAnimation on fan {
        running: owl.mood === "hot"
        loops: Animation.Infinite
        onRunningChanged: if (!running) owl.fan = 0
        NumberAnimation { to: 40; duration: 160; easing.type: Easing.OutQuad }
        NumberAnimation { to: 5; duration: 160; easing.type: Easing.InQuad }
    }
    // Thinking: eyes up and to the side.
    onMoodChanged: {
        if (mood === "thinking") {
            lookX = 0.7;
            lookY = -0.8;
        }
    }

    // Idle life: blinks, tilts, hops, ruffles, looking around.
    Timer {
        interval: 4200
        running: owl.visible && !owl.asleep
        repeat: true
        onTriggered: {
            interval = 2500 + Math.random() * 4000;
            if (owl.lid < 0.9)
                blink.restart();
        }
    }
    Timer {
        interval: 6000
        running: owl.visible && (owl.mood === "awake" || owl.mood === "focus")
        repeat: true
        onTriggered: {
            interval = 5000 + Math.random() * 7000;
            const r = Math.random();
            if (owl.mood === "focus") {
                if (r < 0.3) {
                    tiltAnim.to = (Math.random() < 0.5 ? -1 : 1) * 6;
                    tiltAnim.restart();
                }
                return;
            }
            if (r < 0.3) {
                tiltAnim.to = (Math.random() < 0.5 ? -1 : 1) * (10 + Math.random() * 10);
                tiltAnim.restart();
            } else if (r < 0.45)
                hop.restart();
            else if (r < 0.6)
                ruffle.restart();
            else if (!owl.tracking && !owl.hovered)
                owl.glance(Math.random() * 2 - 1, Math.random() * 1.2 - 0.6, 1800);
        }
    }

    // --- Drawing, in a 100×120 box scaled to `size`.
    component Eye: Item {
        id: eye
        width: 24
        height: 24
        clip: true
        Rectangle {
            anchors.fill: parent
            radius: 12
            color: Theme.yellow
            border.width: 1.5
            border.color: Qt.darker(Theme.yellow, 1.5)
            visible: !owl.happy
            Rectangle {
                width: 12
                height: 12
                radius: 6
                scale: owl.mood === "alarmed" || owl.feeding ? 0.65 : 1
                Behavior on scale { NumberAnimation { duration: 200 } }
                x: 6 + owl.lookX * 5
                y: 6 + owl.lookY * 5
                color: owl.inkColor
                Rectangle {
                    x: 2.5
                    y: 2.5
                    width: 3.5
                    height: 3.5
                    radius: 2
                    color: "white"
                    opacity: 0.9
                }
            }
        }
        // Eyelid, from the top.
        Rectangle {
            width: parent.width
            height: owl.happy ? parent.height : parent.height * owl.lid
            color: owl.faceColor
            Behavior on height { enabled: owl.blinkLid === 0; NumberAnimation { duration: 250 } }
        }
        Shape {
            anchors.fill: parent
            visible: owl.happy || owl.lid > 0.9
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: owl.inkColor
                strokeWidth: 1.8
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathSvg { path: owl.happy ? "M 4 15 Q 12 6 20 15" : "M 4 12 Q 12 19 20 12" }
            }
        }
    }

    component Heart: Text {
        id: heart
        property real dx: 0
        text: ""
        color: Theme.pink
        font.family: Theme.font
        font.pixelSize: 12
        opacity: 0
        function go() {
            fly.restart();
        }
        ParallelAnimation {
            id: fly
            NumberAnimation { target: heart; property: "y"; from: 20; to: -16; duration: 1100; easing.type: Easing.OutQuad }
            NumberAnimation { target: heart; property: "x"; from: 46; to: 46 + heart.dx; duration: 1100 }
            SequentialAnimation {
                NumberAnimation { target: heart; property: "opacity"; to: 1; duration: 150 }
                PauseAnimation { duration: 600 }
                NumberAnimation { target: heart; property: "opacity"; to: 0; duration: 350 }
            }
        }
    }

    Item {
        id: rig
        width: 100
        height: 120
        scale: owl.s
        transformOrigin: Item.TopLeft
        transform: Translate { y: owl.hopY }

        // Feet, gripping the pane's edge.
        Repeater {
            model: [32, 56]
            Rectangle {
                required property int modelData
                x: modelData
                y: 111
                width: 13
                height: 8
                radius: 4
                color: Qt.darker(Theme.peach, 1.15)
            }
        }

        // Wings, behind the body's edge; they open around the shoulder.
        Shape {
            x: 4
            y: 52
            width: 22
            height: 52
            preferredRendererType: Shape.CurveRenderer
            transform: Rotation { origin.x: 18; origin.y: 4; angle: owl.wingOut + owl.puff * 6 }
            ShapePath {
                fillColor: owl.wingColor
                strokeColor: "transparent"
                PathSvg { path: "M 18 0 C 4 8 0 30 6 52 C 16 44 22 24 18 0 Z" }
            }
        }
        Shape {
            x: 74
            y: 52
            width: 22
            height: 52
            preferredRendererType: Shape.CurveRenderer
            transform: Rotation { origin.x: 4; origin.y: 4; angle: -(owl.wingOut + owl.fan + owl.puff * 6) }
            ShapePath {
                fillColor: owl.wingColor
                strokeColor: "transparent"
                PathSvg { path: "M 4 0 C 18 8 22 30 16 52 C 6 44 0 24 4 0 Z" }
            }
        }

        // Body and belly.
        Item {
            x: 14
            y: 36
            width: 72
            height: 80
            transform: Scale {
                origin.x: 36
                origin.y: 80
                xScale: 1 + owl.puff * 0.1
                yScale: 1 + owl.breath * 0.025 + owl.puff * 0.05 - (owl.dancing ? owl.bob * 0.04 : 0)
            }
            Rectangle {
                anchors.fill: parent
                radius: 36
                color: owl.bodyColor
            }
            Rectangle {
                x: 16
                y: 24
                width: 40
                height: 50
                radius: 20
                color: owl.bellyColor
            }
            Repeater {
                model: [[26, 36], [40, 36], [33, 46], [47, 46], [26, 56], [40, 56]]
                Shape {
                    required property var modelData
                    x: modelData[0] - 4
                    y: modelData[1]
                    width: 8
                    height: 5
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: owl.markColor
                        strokeWidth: 1.4
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        PathSvg { path: "M 0 0 Q 4 5 8 0" }
                    }
                }
            }
        }

        // Head: tufts, face, eyes, beak. Turns a little toward what it watches.
        Item {
            id: head
            x: 6 + owl.lookX * 3
            y: owl.bob * (owl.dancing ? 4 : 2)
            width: 88
            height: 66
            transformOrigin: Item.Bottom
            rotation: owl.tilt + owl.lookX * 4 + (owl.dancing ? owl.beatSide * owl.bob * 7 : 0)

            Shape {
                width: 88
                height: 30
                preferredRendererType: Shape.CurveRenderer
                transform: Scale { origin.x: 44; origin.y: 24; yScale: 1 + owl.tuftUp * 0.3 }
                ShapePath {
                    fillColor: owl.wingColor
                    strokeColor: "transparent"
                    PathSvg { path: "M 10 26 L 6 2 L 32 16 Z M 78 26 L 82 2 L 56 16 Z" }
                }
            }
            Rectangle {
                x: 4
                y: 8
                width: 80
                height: 58
                radius: 29
                color: owl.bodyColor
            }
            // Facial disc.
            Rectangle {
                x: 12
                y: 14
                width: 32
                height: 34
                radius: 16
                color: owl.faceColor
            }
            Rectangle {
                x: 44
                y: 14
                width: 32
                height: 34
                radius: 16
                color: owl.faceColor
            }
            Eye {
                x: 16
                y: 19
            }
            Eye {
                x: 48
                y: 19
            }
            // Headphones, while music plays.
            Item {
                visible: owl.grooving
                Shape {
                    width: 88
                    height: 40
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: Theme.surface0
                        strokeWidth: 4
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        PathSvg { path: "M 3 34 Q 4 4 44 4 Q 84 4 85 34" }
                    }
                }
                Repeater {
                    model: [-3, 81]
                    Rectangle {
                        required property int modelData
                        x: modelData
                        y: 26
                        width: 10
                        height: 20
                        radius: 4
                        color: Theme.mauve
                        border.width: 1.5
                        border.color: Theme.surface0
                    }
                }
            }
            // Reading glasses, during focus.
            Item {
                visible: owl.mood === "focus"
                Repeater {
                    model: [13, 45]
                    Rectangle {
                        required property int modelData
                        x: modelData
                        y: 16
                        width: 30
                        height: 30
                        radius: 15
                        color: Qt.alpha(Theme.sapphire, 0.12)
                        border.width: 2
                        border.color: Theme.text
                    }
                }
                Rectangle {
                    x: 42
                    y: 27
                    width: 4
                    height: 2
                    color: Theme.text
                }
            }
            // Beak: the lower half drops as it speaks.
            Shape {
                x: 38
                y: 40
                width: 12
                height: 16
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: Qt.darker(Theme.peach, 1.2)
                    strokeColor: "transparent"
                    PathSvg { path: "M 2 4 L 10 4 L 6 " + (11 + owl.beakOpen * 4) + " Z" }
                }
                ShapePath {
                    fillColor: Theme.peach
                    strokeColor: "transparent"
                    PathSvg { path: "M 0 0 L 12 0 L 6 " + (10 - owl.beakOpen * 3) + " Z" }
                }
            }
            // Sweat, when hot.
            Shape {
                x: 2
                y: 22
                width: 8
                height: 12
                visible: owl.mood === "hot"
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: Theme.sapphire
                    strokeColor: "transparent"
                    PathSvg { path: "M 4 0 Q 8 7 6 10 Q 4 12 2 10 Q 0 7 4 0 Z" }
                }
                SequentialAnimation on y {
                    running: owl.mood === "hot"
                    loops: Animation.Infinite
                    NumberAnimation { from: 18; to: 34; duration: 1100; easing.type: Easing.InQuad }
                }
            }

            // Sunglasses, on a warm clear day.
            Item {
                visible: owl.shades
                Repeater {
                    model: [14, 46]
                    Rectangle {
                        required property int modelData
                        x: modelData
                        y: 20
                        width: 28
                        height: 19
                        radius: 8
                        color: Qt.alpha("#101018", 0.92)
                        border.width: 1.5
                        border.color: owl.inkColor
                        Rectangle {
                            x: 5
                            y: 4
                            width: 8
                            height: 3
                            radius: 1.5
                            rotation: -20
                            color: Qt.alpha("white", 0.55)
                        }
                    }
                }
                Rectangle {
                    x: 42
                    y: 26
                    width: 4
                    height: 2.5
                    color: owl.inkColor
                }
            }

            // Hats: the season first, else a beanie in the snow.
            Item {
                visible: owl.hat === "santa"
                Shape {
                    width: 100
                    height: 46
                    y: -30
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: Theme.red
                        strokeColor: "transparent"
                        PathSvg { path: "M 18 42 C 16 6 34 -4 50 -2 C 70 0 82 14 86 30 C 80 24 74 26 72 42 Z" }
                    }
                }
                Rectangle {
                    x: 79
                    y: -6
                    width: 13
                    height: 13
                    radius: 6.5
                    color: "#f4f1ec"
                }
                Rectangle {
                    x: 14
                    y: 6
                    width: 62
                    height: 11
                    radius: 5.5
                    color: "#f4f1ec"
                }
            }
            Item {
                visible: owl.hat === "witch"
                Shape {
                    width: 88
                    height: 40
                    y: -32
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: Qt.darker(Theme.mauve, 2.2)
                        strokeColor: "transparent"
                        PathSvg { path: "M 28 38 L 60 38 L 54 22 Q 52 6 68 0 Q 46 4 40 22 Z" }
                    }
                }
                Rectangle {
                    x: 31
                    y: -2
                    width: 27
                    height: 5
                    color: Theme.peach
                }
                Rectangle {
                    x: 10
                    y: 4
                    width: 68
                    height: 9
                    radius: 4.5
                    color: Qt.darker(Theme.mauve, 2.2)
                }
            }
            Item {
                visible: owl.hat === "party"
                Shape {
                    width: 88
                    height: 40
                    y: -30
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: Theme.yellow
                        strokeColor: "transparent"
                        PathSvg { path: "M 32 40 L 44 2 L 56 40 Z" }
                    }
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Theme.pink
                        strokeWidth: 2.5
                        PathSvg { path: "M 38 22 L 50 16 M 35 32 L 53 25" }
                    }
                }
                Rectangle {
                    x: 38
                    y: -34
                    width: 12
                    height: 12
                    radius: 6
                    color: Theme.pink
                }
            }
            Item {
                visible: owl.hat === "beanie"
                Shape {
                    width: 88
                    height: 30
                    y: -12
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: Theme.blue
                        strokeColor: "transparent"
                        PathSvg { path: "M 12 30 Q 14 0 44 0 Q 74 0 76 30 Z" }
                    }
                }
                Rectangle {
                    x: 10
                    y: 12
                    width: 68
                    height: 10
                    radius: 5
                    color: Qt.darker(Theme.blue, 1.25)
                }
                Rectangle {
                    x: 37
                    y: -20
                    width: 14
                    height: 14
                    radius: 7
                    color: Theme.rosewater
                }
            }
        }

        // Scarf, when cold: over the neck, one end hanging.
        Item {
            visible: owl.scarf
            Rectangle {
                x: 58
                y: 60
                width: 12
                height: 30
                radius: 4
                rotation: -10
                color: Qt.darker(Theme.red, 1.15)
            }
            Rectangle {
                x: 18
                y: 56
                width: 64
                height: 12
                radius: 6
                color: Theme.red
                Repeater {
                    model: [14, 30, 46]
                    Rectangle {
                        required property int modelData
                        x: modelData
                        width: 5
                        height: parent.height
                        color: Qt.alpha(Theme.rosewater, 0.8)
                    }
                }
            }
        }

        // Umbrella in the rain, held by the right wing.
        Item {
            visible: owl.umbrella
            Rectangle {
                x: 89
                y: -12
                width: 2.5
                height: 84
                color: owl.inkColor
            }
            Shape {
                width: 130
                height: 90
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: owl.inkColor
                    strokeWidth: 2.5
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathSvg { path: "M 90 72 Q 90 80 85 80 Q 80 80 80 75" }
                }
            }
            Shape {
                y: -50
                width: 130
                height: 50
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: Theme.blue
                    strokeColor: "transparent"
                    PathSvg { path: "M 54 40 Q 90 -6 126 40 Q 117 33 108 40 Q 99 33 90 40 Q 81 33 72 40 Q 63 33 54 40 Z" }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.darker(Theme.blue, 1.3)
                    strokeWidth: 1.2
                    PathSvg { path: "M 90 17 L 90 40 M 90 17 Q 78 26 72 40 M 90 17 Q 102 26 108 40" }
                }
            }
        }

        // Notes rising while it dances.
        Repeater {
            model: 3
            Text {
                id: note
                required property int index
                visible: owl.dancing
                text: "\u{f075a}"
                color: [Theme.mauve, Theme.teal, Theme.pink][index]
                font.family: Theme.font
                font.pixelSize: 11 + (index % 2) * 4
                opacity: 0
                SequentialAnimation {
                    running: owl.dancing && owl.visible
                    loops: Animation.Infinite
                    PauseAnimation { duration: note.index * 900 }
                    ParallelAnimation {
                        NumberAnimation { target: note; property: "y"; from: 40; to: -8; duration: 2400; easing.type: Easing.OutQuad }
                        NumberAnimation { target: note; property: "x"; from: note.index === 1 ? -6 : 92; to: note.index === 1 ? -18 : 104; duration: 2400; easing.type: Easing.InOutSine }
                        SequentialAnimation {
                            NumberAnimation { target: note; property: "opacity"; to: 0.9; duration: 300 }
                            PauseAnimation { duration: 1500 }
                            NumberAnimation { target: note; property: "opacity"; to: 0; duration: 600 }
                        }
                    }
                    PauseAnimation { duration: (2 - note.index) * 900 }
                }
            }
        }

        // Alarm: a "!" over the right tuft.
        Rectangle {
            visible: owl.mood === "alarmed"
            x: 82
            y: -6
            width: 18
            height: 18
            radius: 9
            color: Theme.red
            Text {
                anchors.centerIn: parent
                text: "!"
                color: Theme.crust
                font.family: Theme.font
                font.pixelSize: 13
                font.bold: true
            }
            SequentialAnimation on scale {
                running: owl.mood === "alarmed"
                loops: Animation.Infinite
                NumberAnimation { to: 1.2; duration: 400; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 400; easing.type: Easing.InOutSine }
            }
        }

        // Asleep: z's drifting up.
        Repeater {
            model: 3
            Text {
                id: zed
                required property int index
                visible: owl.asleep
                text: "z"
                color: Theme.lavender
                font.family: Theme.font
                font.pixelSize: 10 + index * 3
                font.bold: true
                x: 78
                opacity: 0
                SequentialAnimation {
                    running: owl.asleep
                    loops: Animation.Infinite
                    PauseAnimation { duration: zed.index * 700 }
                    ParallelAnimation {
                        NumberAnimation { target: zed; property: "y"; from: 14; to: -22; duration: 2100 }
                        NumberAnimation { target: zed; property: "x"; from: 76; to: 92; duration: 2100 }
                        SequentialAnimation {
                            NumberAnimation { target: zed; property: "opacity"; to: 0.9; duration: 400 }
                            PauseAnimation { duration: 1100 }
                            NumberAnimation { target: zed; property: "opacity"; to: 0; duration: 600 }
                        }
                    }
                    PauseAnimation { duration: (2 - zed.index) * 700 }
                }
            }
        }

        // Hearts when petted.
        Item {
            id: hearts
            function burst() {
                h1.go();
                h2.go();
                h3.go();
            }
            Heart { id: h1; dx: -22 }
            Heart { id: h2; dx: 0; font.pixelSize: 15 }
            Heart { id: h3; dx: 20 }
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onEntered: owl.hovered = true
        onExited: owl.hovered = false
        onPositionChanged: mouse => {
            if (Date.now() >= owl.glanceUntil && owl.mood !== "thinking")
                owl.lookAt(mouse.x - owl.width / 2, mouse.y - owl.height * 0.3);
        }
        onClicked: mouse => {
            if (owl.puppet) {
                owl.dismissed();
                return;
            }
            if (mouse.button === Qt.RightButton) {
                Quickshell.execDetached(["qs", "ipc", "call", "ask", "toggle"]);
                return;
            }
            if (owl.asleep) {
                owl.awakeUntil = Date.now() + 2 * 60000;
                owl.clock = Date.now();
                stretch.restart();
                owl.say("Hoo? …oh. It's " + Qt.formatTime(new Date(), "HH:mm") + ". Shouldn't you be asleep?", 6000, true);
                return;
            }
            pet.restart();
            owl.say(owl.quip(), 6000, true);
        }
    }

    // The bubble, above and to the right of the head; not scaled with the owl.
    Rectangle {
        id: bubble
        x: owl.width * 0.78
        y: -height + 8 * owl.s
        width: Math.min(280, measure.advanceWidth + 26)
        height: said.implicitHeight + 16
        radius: 12
        color: Qt.alpha(Theme.base, 0.88)
        border.width: 1
        border.color: owl.mood === "alarmed" ? Theme.red : Qt.alpha(Theme.mauve, 0.6)
        opacity: owl.line !== "" ? 1 : 0
        visible: opacity > 0
        scale: owl.line !== "" ? 1 : 0.85
        transformOrigin: Item.BottomLeft
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }

        Rectangle {
            x: 10
            y: parent.height - 6
            width: 12
            height: 12
            rotation: 45
            color: parent.color
            border.width: 1
            border.color: parent.border.color
            z: -1
        }
        TextMetrics {
            id: measure
            font: said.font
            text: owl.line
        }
        Text {
            id: said
            x: 12
            y: 8
            width: bubble.width - 24
            text: owl.line
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
        }
    }
}
