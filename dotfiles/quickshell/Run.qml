pragma Singleton
import QtQuick
import Quickshell

// Shell helpers shared by every module.
Singleton {
    readonly property string home: Quickshell.env("HOME")
    readonly property string hyprScripts: home + "/.config/hypr/scripts/"
    readonly property string scripts: home + "/.config/quickshell/scripts/"

    function sh(cmd) {
        Quickshell.execDetached(["sh", "-c", cmd]);
    }
    function script(name) {
        Quickshell.execDetached(["sh", "-c", hyprScripts + name]);
    }
}
