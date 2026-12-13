import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services

// Focus mode: the bar shrinks to a thin line along the top edge. One segment
// per workspace on the left, one per agent in the middle (a small dot hangs
// under an agent that needs you), and the countdown on the right.
PanelWindow {
    id: win
    anchors { top: true; left: true; right: true }
    implicitHeight: 34
    exclusiveZone: line.height           // windows only make room for the line itself
    color: "transparent"
    visible: Modes.mode === "focus"
    WlrLayershell.namespace: Theme.riceId + "-focusline"
    WlrLayershell.layer: WlrLayer.Top
    mask: Region {}                      // only to look at: clicks go to what is below

    Rectangle {
        id: line
        width: parent.width; height: 10
        color: Theme.panel
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.outline }
    }

    component Segment: Rectangle {
        y: 3; height: 4; border.width: Theme.line; border.color: Theme.ink
        Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 180 } }
    }

    // Workspaces
    Row {
        x: 12; spacing: 4
        Repeater {
            model: Settings.workspaces
            Segment {
                required property int index
                readonly property bool current: Hyprland.focusedWorkspace?.id === index + 1
                readonly property bool occupied: Hyprland.workspaces.values.some(w => w.id === index + 1)
                width: current ? 34 : 16
                color: current ? Theme.accent : occupied ? Theme.alpha(Theme.text, 0.7) : Theme.alpha(Theme.muted, 0.35)
            }
        }
    }

    // Agents: the colour says working, done or needs you
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 4
        Repeater {
            model: Agents.sessions.slice(0, 12)
            Item {
                id: agent
                required property var modelData
                readonly property bool asks: ["needs", "error", "lost"].includes(modelData.state)
                width: 46; height: win.height
                Segment {
                    width: parent.width
                    color: agent.modelData.state === "idle" ? Theme.alpha(Theme.muted, 0.5) : Agents.colorOf(agent.modelData.state)
                }
                // "needs you" is the only alert in focus mode: a small dot
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 14; width: 12; height: 12; border.width: Theme.line; border.color: Theme.ink
                    color: Theme.needs
                    visible: agent.asks
                    SequentialAnimation on scale {
                        running: agent.asks; loops: Animation.Infinite
                        NumberAnimation { to: 1.25; duration: 500; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1;    duration: 500; easing.type: Easing.InOutSine }
                    }
                }
            }
        }
    }

    // The timer: a segment that runs out, and the minutes left on a small tab
    Segment {
        id: track
        visible: Modes.until > 0 || Focus.active
        x: parent.width - width - 12; width: 120
        color: Theme.alpha(Theme.muted, 0.35)
        Rectangle {
            height: parent.height; border.width: Theme.line; border.color: Theme.ink
            width: parent.width * (Focus.active ? 1 - Focus.progress : Modes.total > 0 ? Math.min(1, Modes.remaining / Modes.total) : 1)
            color: Theme.accent
            Behavior on width { NumberAnimation { duration: 900 } }
        }
    }
    Rectangle {
        visible: Modes.until > 0 || Focus.active
        x: track.x + track.width - width; y: line.height - 1
        width: left.implicitWidth + 18; height: 15
        bottomLeftRadius: 8; bottomRightRadius: 8
        color: Theme.panel
        Text {
            id: left
            anchors.centerIn: parent
            text: Focus.active ? (Focus.paused ? "paused" : Focus.leftText) : Modes.remainingText
            font.family: Theme.uiFont; font.pixelSize: 10; font.weight: Font.DemiBold
            color: Theme.text
        }
    }
}
