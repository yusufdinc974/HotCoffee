import QtQuick
import QtQuick.Shapes
import qs.services

// An agent as a small robot. Its eyes show the mood: focused while working,
// wide with a raised hand when it needs you, happy when done, resting when idle.
Item {
    id: bot
    property string state_: "idle"
    readonly property color tint: Agents.colorOf(state_)
    readonly property color ink: Theme.dark ? Theme.bg : Theme.text
    readonly property color glow: Theme.dark ? Theme.text : Theme.surface
    width: 150; height: 150

    // Antenna
    Rectangle { x: 72; y: 6; width: 6; height: 22; radius: 3; color: bot.tint }
    Rectangle {
        x: 68; y: 0; width: 14; height: 14; radius: 7; color: bot.tint
        SequentialAnimation on opacity {
            running: bot.state_ === "working"; loops: Animation.Infinite; alwaysRunToEnd: true
            NumberAnimation { to: 0.35; duration: 700 } NumberAnimation { to: 1; duration: 700 }
        }
    }

    // Raised hand
    Shape {
        anchors.fill: parent
        visible: bot.state_ === "needs"
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: bot.tint; strokeWidth: 12; capStyle: ShapePath.RoundCap; fillColor: "transparent"
            PathSvg { path: "M136 70l10-36" }
        }
        transformOrigin: Item.Right
        SequentialAnimation on rotation {
            running: bot.state_ === "needs"; loops: Animation.Infinite
            NumberAnimation { to: 6; duration: 260 } NumberAnimation { to: -4; duration: 260 }
        }
    }

    // Head and visor
    Rectangle { x: 15; y: 26; width: 120; height: 104; radius: 38; color: bot.tint }
    Rectangle { x: 33; y: 52; width: 84; height: 46; radius: 20; color: bot.ink }

    // Eyes
    Repeater {
        model: [50, 88]
        Item {
            required property int modelData
            x: modelData; y: 60; width: 12; height: 30
            Rectangle {   // working: tall eyes that blink; needs: round wide eyes
                visible: bot.state_ === "working" || bot.state_ === "needs"
                anchors.centerIn: parent
                width: bot.state_ === "needs" ? 18 : 12
                height: bot.state_ === "needs" ? 18 : 18
                radius: width / 2
                color: bot.glow
                SequentialAnimation on scale {
                    running: bot.state_ === "working"; loops: Animation.Infinite
                    PauseAnimation { duration: 2600 }
                    NumberAnimation { to: 0.15; duration: 90 } NumberAnimation { to: 1; duration: 110 }
                }
            }
            Rectangle {   // idle: resting line
                visible: bot.state_ === "idle"
                anchors.centerIn: parent
                width: 18; height: 6; radius: 3; color: bot.glow; opacity: 0.7
            }
        }
    }
    Shape {   // done: happy arcs
        anchors.fill: parent
        visible: bot.state_ === "done"
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: bot.glow; strokeWidth: 6; capStyle: ShapePath.RoundCap; fillColor: "transparent"
            PathSvg { path: "M46 80q10-14 20 0M84 80q10-14 20 0" }
        }
    }
}
