pragma Singleton
import QtQuick
import Quickshell

// What athena is up to, for the owl on the clock (Owl.qml): Ask.qml and
// Briefing.qml are instances in shell.qml, so they report here.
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
}
