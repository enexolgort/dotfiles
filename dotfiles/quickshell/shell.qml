//@ pragma UseQApplication
// QApplication mode: tray icons' right-click menus need it.
// The desktop bar, its menus and launcher (Menu.qml), OSD (Osd.qml), power
// menu (Power.qml), theme and wallpaper carousels, stream cockpit, Ask athena and its briefing, the clock
// and sticky notes on the wallpaper, the screenshot studio; hypr/scripts/bar.sh starts it.
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    // `qs ipc call shell reload`, by hand: theme-apply.sh restarts the bar instead.
    IpcHandler {
        target: "shell"
        function reload(): void {
            Quickshell.reload(false);
        }
    }

    Menu {}
    Osd {}
    Power {}
    ThemePicker {}
    WallpaperPicker {}
    Cockpit {}
    Ask {}
    Briefing {}
    OwlFlight {}
    Desk {}
    Hype {}
    NotifCenter {}
    Lock {}
    Overview {}
    Search {}
    Clipboard {}
    Notes {}
    Studio {}
    Colors {}
    Switcher {}

    Variants {
        model: Quickshell.screens
        delegate: Component {
            Bar {}
        }
    }
}
