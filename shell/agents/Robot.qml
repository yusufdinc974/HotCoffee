import QtQuick
import QtQuick.Shapes
import qs.services

// An agent as a small robot. Focused eyes and a pulsing chest light while it
// works, a raised hand when it needs you, happy eyes when done, asleep when idle.
Item {
    id: bot
    property string state_: "idle"
    property color tint: Agents.colorOf(state_)          // who it is
    readonly property color mood: Agents.colorOf(state_)  // how it is doing
    readonly property color light: Qt.lighter(tint, 1.18)
    readonly property color shade: Qt.darker(tint, 1.25)
    readonly property color ink: Theme.dark ? Theme.bg : Theme.text
    readonly property color glow: Theme.dark ? Theme.text : Theme.surface
    readonly property bool upset: state_ === "error" || state_ === "lost"
    width: 180; height: 200

    Zzz { x: 140; y: 0; visible: bot.state_ === "idle" }
    Sparkle { x: 4; y: 30; tint: bot.light; visible: bot.state_ === "done" }
    Sparkle { x: 156; y: 8; width: 24; height: 24; tint: bot.light; delay: 400; visible: bot.state_ === "done" }

    // Shadow on the floor
    Rectangle { x: 34; y: 186; width: 112; height: 12; radius: 6; color: Qt.rgba(0, 0, 0, 0.22) }

    Item {
        id: figure
        width: parent.width; height: parent.height

        // Arms
        Rectangle { x: 34; y: 140; width: 17; height: 38; radius: 8.5; color: bot.shade }
        Rectangle { x: 129; y: 140; width: 17; height: 38; radius: 8.5; color: bot.shade; visible: bot.state_ !== "needs" }
        // Body
        Rectangle {
            x: 50; y: 134; width: 80; height: 54; radius: 22
            gradient: Gradient {
                GradientStop { position: 0; color: bot.tint }
                GradientStop { position: 1; color: bot.shade }
            }
            Rectangle {   // chest light
                anchors.centerIn: parent
                width: 20; height: 20; radius: 10
                color: bot.ink
                Rectangle {
                    anchors.centerIn: parent
                    width: 12; height: 12; radius: 6
                    color: bot.state_ === "idle" ? Theme.alpha(bot.glow, 0.3) : bot.glow
                    SequentialAnimation on opacity {
                        running: bot.state_ === "working"; loops: Animation.Infinite; alwaysRunToEnd: true
                        NumberAnimation { to: 0.25; duration: 600 } NumberAnimation { to: 1; duration: 600 }
                    }
                }
            }
        }
        Rectangle { x: 78; y: 122; width: 24; height: 16; color: bot.shade }   // neck

        // Antenna
        Rectangle { x: 87; y: 12; width: 6; height: 22; radius: 3; color: bot.shade }
        Rectangle {
            x: 76; y: -6; width: 28; height: 28; radius: 14
            color: Theme.alpha(bot.light, 0.28)
            visible: bot.state_ === "working" || bot.state_ === "needs"
            SequentialAnimation on scale {
                running: parent.visible; loops: Animation.Infinite
                NumberAnimation { to: 1.35; duration: 700 } NumberAnimation { to: 0.8; duration: 700 }
            }
        }
        Rectangle { x: 82; y: 0; width: 16; height: 16; radius: 8; color: bot.light }

        // Ears
        Rectangle { x: 10; y: 66; width: 16; height: 30; radius: 7; color: bot.shade }
        Rectangle { x: 154; y: 66; width: 16; height: 30; radius: 7; color: bot.shade }

        // Head
        Rectangle {
            x: 20; y: 30; width: 140; height: 100; radius: 40
            gradient: Gradient {
                GradientStop { position: 0; color: bot.light }
                GradientStop { position: 1; color: bot.tint }
            }
        }
        Rectangle { x: 40; y: 40; width: 46; height: 8; radius: 4; color: Qt.rgba(1, 1, 1, 0.3) }   // shine on the head

        // Visor
        Rectangle {
            x: 38; y: 54; width: 104; height: 54; radius: 25; color: bot.ink
            Rectangle { x: 10; y: 7; width: 30; height: 6; radius: 3; color: Qt.rgba(1, 1, 1, 0.12) }
        }

        // Eyes
        Repeater {
            model: [68, 112]
            Item {
                required property int modelData
                x: modelData - 10; y: 68; width: 20; height: 26
                Rectangle {
                    visible: bot.state_ === "working" || bot.state_ === "needs"
                    anchors.centerIn: parent
                    width: bot.state_ === "needs" ? 20 : 13
                    height: bot.state_ === "needs" ? 20 : 20
                    radius: width / 2
                    color: bot.glow
                    SequentialAnimation on scale {
                        running: bot.state_ === "working"; loops: Animation.Infinite; alwaysRunToEnd: true
                        PauseAnimation { duration: 2600 }
                        NumberAnimation { to: 0.12; duration: 90 } NumberAnimation { to: 1; duration: 110 }
                    }
                }
            }
        }
        Shape {
            anchors.fill: parent
            visible: bot.state_ === "done" || bot.state_ === "idle" || bot.upset
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: bot.state_ === "idle" ? Theme.alpha(bot.glow, 0.7) : bot.glow
                strokeWidth: 6; capStyle: ShapePath.RoundCap; fillColor: "transparent"
                PathSvg {
                    path: bot.upset ? "M59 72l18 18M77 72l-18 18M103 72l18 18M121 72l-18 18"
                        : bot.state_ === "done" ? "M57 86q11-15 22 0M101 86q11-15 22 0"
                                                : "M58 80q10 8 20 0M102 80q10 8 20 0"
                }
            }
        }
        // A small smile under the eyes
        Shape {
            anchors.fill: parent
            visible: bot.state_ === "done" || bot.state_ === "working"
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Theme.alpha(bot.glow, 0.85); strokeWidth: 4; capStyle: ShapePath.RoundCap; fillColor: "transparent"
                PathSvg { path: bot.state_ === "done" ? "M82 96q8 7 16 0" : "M85 98q5 3 10 0" }
            }
        }

        // A raised, waving hand when it needs you
        Shape {
            id: hand
            anchors.fill: parent
            visible: bot.state_ === "needs"
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: bot.shade; strokeWidth: 15; capStyle: ShapePath.RoundCap; fillColor: "transparent"
                PathSvg { path: "M136 152q30-4 32-46" }
            }
            ShapePath { fillColor: bot.light; strokeColor: "transparent"; PathSvg { path: "M156 100a12 12 0 1 0 24 0a12 12 0 1 0-24 0z" } }
            transform: Rotation {
                origin.x: 136; origin.y: 152
                SequentialAnimation on angle {
                    running: hand.visible; loops: Animation.Infinite
                    NumberAnimation { to: 9; duration: 260; easing.type: Easing.InOutSine }
                    NumberAnimation { to: -7; duration: 260; easing.type: Easing.InOutSine }
                }
            }
        }

        // It bobs a little while working
        SequentialAnimation on y {
            running: bot.state_ === "working"; loops: Animation.Infinite; alwaysRunToEnd: true
            NumberAnimation { to: -4; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0; duration: 900; easing.type: Easing.InOutSine }
        }
    }
}
