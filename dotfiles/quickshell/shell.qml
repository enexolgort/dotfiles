//@ pragma UseQApplication
// QApplication mode: tray icons' right-click menus need it.
// The desktop bar, its menus and launcher (Menu.qml), OSD (Osd.qml) and
// power menu (Power.qml); hypr/scripts/bar.sh starts it.
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    // hypr/scripts/theme-apply.sh calls it once every file is written.
    IpcHandler {
        target: "shell"
        function reload(): void {
            Quickshell.reload(false);
        }
    }

    Menu {}
    Osd {}
    Power {}

    Variants {
        model: Quickshell.screens
        delegate: Component {
            Bar {}
        }
    }
}
