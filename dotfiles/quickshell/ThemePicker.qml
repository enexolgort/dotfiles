// Theme carousel (Super+T, hypr/scripts/theme-menu.sh): one card per
// hypr/themes/*.theme, each a small desktop in its palette. The picker itself
// takes the selected palette as you move; Enter applies it for real with
// theme-apply.sh, which restarts the shell.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: picker

    property bool active: false
    property var themes: []   // { name, label, c: { slot: "#rrggbb" }, dark }
    property string current: ""
    property int index: 0
    readonly property var sel: themes[index] ?? null
    function c(slot) {
        return sel ? sel.c[slot] : Theme[slot];
    }

    function toggle() {
        if (active) {
            active = false;
            return;
        }
        loader.running = true;
    }
    function apply() {
        if (!sel)
            return;
        active = false;
        Quickshell.execDetached([Run.hyprScripts + "theme-apply.sh", sel.name]);
    }

    function parse(text) {
        const list = [];
        let t = null;
        for (const line of text.split("\n")) {
            if (line.startsWith("@@current ")) {
                current = line.slice(10).trim() || "catppuccin-mocha";
            } else if (line.startsWith("@@ ")) {
                t = { name: line.slice(3).trim(), label: "", c: {} };
                list.push(t);
            } else if (t && /^[a-z_0-9]+=/.test(line)) {
                const [k, v] = [line.slice(0, line.indexOf("=")), line.slice(line.indexOf("=") + 1)];
                if (k === "label")
                    t.label = v;
                else if (k === "color_scheme")
                    t.dark = v !== "prefer-light";
                else if (v.startsWith("#"))
                    t.c[k] = v;
            }
        }
        themes = list;
        index = Math.max(0, list.findIndex(x => x.name === current));
        active = true;
    }

    IpcHandler {
        target: "themes"
        function toggle(): void {
            picker.toggle();
        }
    }

    Process {
        id: loader
        command: ["sh", "-c", 'for f in "$HOME"/.config/hypr/themes/*.theme; do echo "@@ $(basename "$f" .theme)"; cat "$f"; done; echo "@@current $(cat "${XDG_STATE_HOME:-$HOME/.local/state}/theme" 2>/dev/null)"']
        stdout: StdioCollector {
            onStreamFinished: picker.parse(text)
        }
    }

    LazyLoader {
        active: picker.active

        PanelWindow {
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.namespace: "quickshell-themes"
            color: "transparent"

            // Backdrop in the selected theme's own colours.
            Rectangle {
                id: backdrop
                anchors.fill: parent
                color: Qt.alpha(picker.c("crust"), 0.82)
                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: Theme.anim } }
                Behavior on color { ColorAnimation { duration: 300 } }
                MouseArea {
                    anchors.fill: parent
                    onClicked: picker.active = false
                }
            }

            Item {
                anchors.fill: parent
                focus: true
                Keys.onPressed: event => {
                    const k = event.key;
                    if (k === Qt.Key_Escape)
                        picker.active = false;
                    else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)
                        picker.apply();
                    else if (k === Qt.Key_Right || k === Qt.Key_Tab || k === Qt.Key_L)
                        list.incrementCurrentIndex();
                    else if (k === Qt.Key_Left || k === Qt.Key_Backtab || k === Qt.Key_H)
                        list.decrementCurrentIndex();
                    else
                        return;
                    event.accepted = true;
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: list.top
                    anchors.bottomMargin: 40
                    text: "THEME"
                    color: picker.c("subtext0")
                    font.family: Theme.font
                    font.pixelSize: 14
                    font.letterSpacing: 8
                    Behavior on color { ColorAnimation { duration: 300 } }
                }

                ListView {
                    id: list
                    anchors.centerIn: parent
                    width: parent.width
                    height: 300
                    orientation: ListView.Horizontal
                    model: picker.themes
                    currentIndex: picker.index
                    onCurrentIndexChanged: picker.index = currentIndex
                    spacing: 28
                    highlightRangeMode: ListView.StrictlyEnforceRange
                    preferredHighlightBegin: width / 2 - 170
                    preferredHighlightEnd: width / 2 + 170
                    highlightMoveDuration: 260
                    keyNavigationWraps: true
                    interactive: false

                    delegate: Item {
                        id: card
                        required property var modelData
                        required property int index
                        readonly property bool isSel: ListView.isCurrentItem
                        readonly property var c: modelData.c
                        width: 340
                        height: 300
                        scale: isSel ? 1 : 0.82
                        opacity: isSel ? 1 : 0.5
                        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                        Behavior on opacity { NumberAnimation { duration: 260 } }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (card.isSel)
                                    picker.apply();
                                else
                                    list.currentIndex = card.index;
                            }
                        }

                        // The small desktop.
                        Rectangle {
                            id: screen
                            width: parent.width
                            height: 210
                            radius: 14
                            clip: true
                            border.width: card.isSel ? 3 : 1
                            border.color: card.isSel ? card.c.mauve : card.c.surface1
                            gradient: Gradient {
                                GradientStop { position: 0; color: card.c.base }
                                GradientStop { position: 1; color: card.c.crust }
                            }

                            // Wallpaper glow.
                            Rectangle {
                                x: 180
                                y: 70
                                width: 200
                                height: 200
                                radius: 100
                                color: card.c.mauve
                                opacity: 0.12
                            }

                            // Bar: workspaces, clock, status.
                            Row {
                                x: 8
                                y: 8
                                spacing: 6
                                Rectangle {
                                    width: 74; height: 16; radius: 6; color: card.c.mantle
                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 3
                                        Rectangle { width: 16; height: 8; radius: 4; color: card.c.mauve }
                                        Repeater { model: 3; delegate: Rectangle { width: 8; height: 8; radius: 4; color: card.c.surface1 } }
                                        Rectangle { width: 12; height: 4; radius: 2; color: card.c.blue; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                }
                                Rectangle {
                                    width: 96; height: 16; radius: 6; color: card.c.mantle
                                    Text {
                                        anchors.centerIn: parent
                                        text: "Mon 07  14:32"
                                        color: card.c.mauve
                                        font.family: Theme.font
                                        font.pixelSize: 8
                                        font.bold: true
                                    }
                                }
                                Rectangle {
                                    width: 140; height: 16; radius: 6; color: card.c.mantle
                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 5
                                        Repeater {
                                            model: ["green", "sapphire", "peach", "yellow", "red"]
                                            delegate: Rectangle {
                                                required property string modelData
                                                width: 14; height: 6; radius: 3; color: card.c[modelData]
                                            }
                                        }
                                    }
                                }
                            }

                            // A terminal with some code.
                            Rectangle {
                                x: 14
                                y: 34
                                width: 196
                                height: 162
                                radius: 8
                                color: card.c.mantle
                                border.width: 1
                                border.color: card.c.surface0
                                Column {
                                    x: 10
                                    y: 10
                                    spacing: 5
                                    Repeater {
                                        model: [
                                            [["ansi5", 22], ["ansi4", 50], ["ansi7", 30]],
                                            [["ansi8", 14], ["ansi2", 36], ["ansi3", 60]],
                                            [["ansi8", 14], ["ansi1", 28], ["ansi7", 18], ["ansi6", 40]],
                                            [["ansi8", 14], ["ansi4", 44], ["ansi3", 52]],
                                            [["ansi5", 22], ["ansi7", 70]],
                                            [],
                                            [["ansi2", 10], ["ansi4", 34], ["ansi7", 24]],
                                            [["ansi8", 14], ["ansi6", 64], ["ansi1", 30]],
                                            [["ansi2", 10], ["mauve", 8]]
                                        ]
                                        delegate: Row {
                                            required property var modelData
                                            spacing: 4
                                            height: 6
                                            Repeater {
                                                model: parent.modelData
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    width: modelData[1]
                                                    height: 6
                                                    radius: 3
                                                    color: card.c[modelData[0]] ?? card.c.text
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // A menu with a selected row.
                            Rectangle {
                                x: 222
                                y: 44
                                width: 104
                                height: 96
                                radius: 8
                                color: card.c.base
                                border.width: 1
                                border.color: card.c.surface1
                                Column {
                                    x: 8
                                    y: 8
                                    spacing: 6
                                    Rectangle { width: 88; height: 14; radius: 4; color: card.c.surface0
                                        Rectangle { x: 6; y: 4; width: 24; height: 6; radius: 3; color: card.c.mauve } }
                                    Rectangle { width: 88; height: 14; radius: 4; color: card.c.surface1
                                        Rectangle { x: 6; y: 4; width: 50; height: 6; radius: 3; color: card.c.text } }
                                    Repeater {
                                        model: [40, 60, 34]
                                        delegate: Rectangle {
                                            required property int modelData
                                            x: 6; width: modelData; height: 6; radius: 3; color: card.c.subtext0
                                        }
                                    }
                                }
                            }

                            // A notification.
                            Rectangle {
                                x: 222
                                y: 150
                                width: 104
                                height: 44
                                radius: 8
                                color: card.c.mantle
                                border.width: 1
                                border.color: card.c.mauve
                                Rectangle { x: 8; y: 10; width: 50; height: 6; radius: 3; color: card.c.text }
                                Rectangle { x: 8; y: 24; width: 80; height: 5; radius: 2.5; color: card.c.subtext0 }
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: screen.bottom
                            anchors.topMargin: 18
                            text: card.modelData.label
                            color: card.isSel ? picker.c("text") : picker.c("overlay0")
                            font.family: Theme.font
                            font.pixelSize: 18
                            font.bold: card.isSel
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: screen.bottom
                            anchors.topMargin: 46
                            text: (card.modelData.name === picker.current ? "current  ·  " : "") + (card.modelData.dark === false ? "light" : "dark")
                            color: picker.c("overlay0")
                            font.family: Theme.font
                            font.pixelSize: 12
                            font.letterSpacing: 2
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: list.bottom
                    anchors.topMargin: 40
                    text: "←  →  choose     Enter  apply     Esc  cancel"
                    color: picker.c("overlay0")
                    font.family: Theme.font
                    font.pixelSize: 12
                    Behavior on color { ColorAnimation { duration: 300 } }
                }
            }
        }
    }
}
