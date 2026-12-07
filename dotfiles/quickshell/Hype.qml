// Hype burst: when the hype meter (Obs.hype) fills, sparks shower down from the
// top of every screen for a few seconds. Clicks go through.
// `qs ipc call hype burst` fires one by hand.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Particles
import Quickshell
import Quickshell.Wayland

Scope {
    id: hype
    property bool active: false

    Connections {
        target: Obs
        function onBurst() {
            hype.active = true;
            end.restart();
        }
    }
    Timer {
        id: end
        interval: 4500
        onTriggered: hype.active = false
    }

    Variants {
        model: hype.active ? Quickshell.screens : []

        delegate: Component {
            PanelWindow {
                required property var modelData
                screen: modelData
                anchors {
                    top: true
                    left: true
                    right: true
                }
                implicitHeight: Math.round(modelData.height * 0.6)
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "quickshell-hype"
                color: "transparent"
                mask: Region {}

                ParticleSystem {
                    id: sys
                    anchors.fill: parent
                }
                ImageParticle {
                    system: sys
                    source: "qrc:///particleresources/star.png"
                    color: Theme.mauve
                    colorVariation: 0.6
                    alpha: 0.9
                    rotationVariation: 180
                    rotationVelocityVariation: 200
                    entryEffect: ImageParticle.Scale
                }
                Emitter {
                    system: sys
                    width: parent.width
                    height: 1
                    emitRate: 220
                    lifeSpan: 2600
                    lifeSpanVariation: 600
                    size: 34
                    sizeVariation: 18
                    endSize: 6
                    velocity: AngleDirection {
                        angle: 90
                        angleVariation: 25
                        magnitude: 260
                        magnitudeVariation: 160
                    }
                    acceleration: PointDirection {
                        y: 120
                    }
                    // Only the first second, then the sparks fall out.
                    Timer {
                        interval: 1400
                        running: true
                        onTriggered: parent.enabled = false
                    }
                }
            }
        }
    }
}
