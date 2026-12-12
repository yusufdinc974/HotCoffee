import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// Zen mode draws nothing, so an agent that needs you shows as a soft glow
// around the edge of the screen, in the "needs" colour.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: Theme.riceId + "-edgeglow"
    WlrLayershell.layer: WlrLayer.Overlay      // above the window that fills the screen
    mask: Region {}

    readonly property bool on: Modes.mode === "zen" && Agents.needing.length + Agents.troubled.length > 0
    readonly property int reach: 44            // how far the glow comes in from the edge
    readonly property color strong: Theme.alpha(Theme.needs, 0.85)
    readonly property color none: Theme.alpha(Theme.needs, 0)
    visible: on || glow.opacity > 0

    Item {
        id: glow
        anchors.fill: parent
        opacity: win.on ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        Item {
            anchors.fill: parent
            SequentialAnimation on opacity {     // it breathes, so it reads as "someone is waiting"
                running: win.on; loops: Animation.Infinite
                NumberAnimation { to: 0.45; duration: 1100; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1;    duration: 1100; easing.type: Easing.InOutSine }
            }
            Rectangle {
                width: parent.width; height: win.reach
                gradient: Gradient {
                    GradientStop { position: 0; color: win.strong }
                    GradientStop { position: 1; color: win.none }
                }
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width; height: win.reach
                gradient: Gradient {
                    GradientStop { position: 0; color: win.none }
                    GradientStop { position: 1; color: win.strong }
                }
            }
            Rectangle {
                width: win.reach; height: parent.height
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: win.strong }
                    GradientStop { position: 1; color: win.none }
                }
            }
            Rectangle {
                anchors.right: parent.right
                width: win.reach; height: parent.height
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: win.none }
                    GradientStop { position: 1; color: win.strong }
                }
            }
        }
    }
}
