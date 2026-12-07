// power-profiles-daemon. Click cycles performance → balanced → power saver.
import QtQuick
import Quickshell.Services.UPower

BarButton {
    readonly property int profile: PowerProfiles.profile
    readonly property var names: ({ [PowerProfile.Performance]: "performance", [PowerProfile.Balanced]: "balanced", [PowerProfile.PowerSaver]: "power saver" })

    text: profile === PowerProfile.Performance ? "\u{f04c5}" : profile === PowerProfile.PowerSaver ? "\u{f0f86}" : "\u{f0f85}"
    color: profile === PowerProfile.Performance ? Theme.red : profile === PowerProfile.PowerSaver ? Theme.green : Theme.blue
    tooltip: "Power profile: " + (names[profile] ?? "?") + "\nClick: next profile"
    padding: 6
    onLeftClicked: PowerProfiles.profile = profile === PowerProfile.Performance ? PowerProfile.Balanced
        : profile === PowerProfile.Balanced ? PowerProfile.PowerSaver
        : (PowerProfiles.hasPerformanceProfile ? PowerProfile.Performance : PowerProfile.Balanced)
}
