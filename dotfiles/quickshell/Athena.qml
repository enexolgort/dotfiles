pragma Singleton
import QtQuick
import Quickshell

// What athena is up to, shared by the owl on the clock (Owl.qml), its flights
// over the windows (OwlFlight.qml), Ask.qml and Briefing.qml: the last two are
// instances in shell.qml, so they report here.
Singleton {
    property bool asking: false      // Ask.qml waits for an answer
    property bool fetching: false    // Briefing.qml waits for the briefing
    property bool speaking: false    // Piper reads the briefing aloud
    property string briefing: ""     // today's summary, for the owl's quips
    readonly property bool thinking: asking || fetching

    signal woke                      // the screen was unlocked
    function wake() {
        woke();
    }

    // Something dropped on the owl, as text: Ask.qml summarizes it.
    signal fed(string name, string kind, string text)
    function feed(name, kind, text) {
        fed(name, kind, text);
    }

    // A line too important to say only on the wallpaper: OwlFlight.qml flies
    // the owl over the windows to deliver it. `perch` is where the owl sits,
    // in its screen's coordinates; `flying` hides the perched one meanwhile.
    property bool flying: false
    property point perch: Qt.point(0, 0)
    property real perchSize: 120
    signal flight(string text, bool alarm)
    function fly(text, alarm) {
        flight(text, alarm ?? false);
    }
}
