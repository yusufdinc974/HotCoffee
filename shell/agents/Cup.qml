import QtQuick
import QtQuick.Shapes
import qs.services

// An agent as a coffee cup. Steam while it works, a ringing bell when it
// needs you, latte art when it is done, half asleep when idle.
Item {
    id: cup
    property string state_: "idle"
    readonly property color tint: Agents.colorOf(state_)
    readonly property color ink: Theme.dark ? Theme.bg : Theme.text
    width: 170; height: 170

    // Steam
    Item {
        id: steam
        anchors.fill: parent
        visible: opacity > 0
        opacity: cup.state_ === "working" ? 0.85 : 0
        Behavior on opacity { NumberAnimation { duration: 400 } }
        Repeater {
            model: [62, 85, 108]
            Shape {
                id: wisp
                required property int modelData
                required property int index
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: Theme.text; strokeWidth: 5; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathSvg { path: "M" + wisp.modelData + " 38c-10-12 10-18 0-32" }
                }
                SequentialAnimation on y {
                    running: cup.state_ === "working"; loops: Animation.Infinite
                    PauseAnimation { duration: wisp.index * 260 }
                    NumberAnimation { from: 4; to: -6; duration: 1500; easing.type: Easing.InOutSine }
                    NumberAnimation { from: -6; to: 4; duration: 1500; easing.type: Easing.InOutSine }
                }
            }
        }
    }

    // Bell
    Shape {
        x: 118; y: 2; width: 44; height: 54
        visible: cup.state_ === "needs"
        preferredRendererType: Shape.CurveRenderer
        transformOrigin: Item.Top
        ShapePath {
            fillColor: cup.tint; strokeColor: "transparent"
            PathSvg { path: "M20 6a16 16 0 0 1 16 16v12l6 8H-2l6-8V22A16 16 0 0 1 20 6z" }
        }
        ShapePath {
            fillColor: cup.tint; strokeColor: "transparent"
            PathSvg { path: "M15 46a5 5 0 1 0 10 0a5 5 0 1 0 -10 0z" }
        }
        SequentialAnimation on rotation {
            running: cup.state_ === "needs"; loops: Animation.Infinite
            NumberAnimation { to: 16; duration: 110 } NumberAnimation { to: -16; duration: 220 }
            NumberAnimation { to: 10; duration: 180 } NumberAnimation { to: 0; duration: 110 }
            PauseAnimation { duration: 900 }
        }
    }

    // Cup body and handle
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"; strokeColor: cup.tint; strokeWidth: 12
            PathSvg { path: "M140 72h10a20 20 0 0 1 0 40h-12" }
        }
        ShapePath {
            fillColor: cup.tint; strokeColor: "transparent"
            PathSvg { path: "M30 58h110v52a46 46 0 0 1-46 46H76a46 46 0 0 1-46-46z" }
        }
    }
    // Coffee
    Rectangle {
        x: 30; y: 50; width: 110; height: 20; radius: 10
        color: cup.state_ === "done" ? "#c9a27a" : "#4b2e1f"
        Behavior on color { ColorAnimation { duration: 400 } }
        Shape {   // latte art: a tick
            anchors.fill: parent
            visible: cup.state_ === "done"
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "#ffffff"; strokeWidth: 4; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                PathSvg { path: "M42 10l9 6 16-12" }
            }
        }
    }

    // Face
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        // eyes
        ShapePath {
            strokeColor: cup.ink; strokeWidth: 5; capStyle: ShapePath.RoundCap
            fillColor: cup.state_ === "working" || cup.state_ === "needs" ? cup.ink : "transparent"
            PathSvg {
                path: cup.state_ === "working" ? "M65 100a3 3 0 1 0 6 0a3 3 0 1 0 -6 0zM99 100a3 3 0 1 0 6 0a3 3 0 1 0 -6 0z"
                    : cup.state_ === "needs"   ? "M62 98a6 6 0 1 0 12 0a6 6 0 1 0 -12 0zM96 98a6 6 0 1 0 12 0a6 6 0 1 0 -12 0z"
                    : cup.state_ === "done"    ? "M60 100q8-9 16 0M94 100q8-9 16 0"
                    :                            "M60 100h16M94 100h16"
            }
        }
        // mouth
        ShapePath {
            strokeColor: cup.ink; strokeWidth: 5; capStyle: ShapePath.RoundCap
            fillColor: cup.state_ === "needs" ? cup.ink : "transparent"
            PathSvg {
                path: cup.state_ === "working" ? "M74 118q11 9 22 0"
                    : cup.state_ === "needs"   ? "M81 122a4 5 0 1 0 8 0a4 5 0 1 0 -8 0z"
                    : cup.state_ === "done"    ? "M72 116q13 12 26 0"
                    :                            "M77 120h16"
            }
        }
    }
    // Shine in the eyes when it is asking
    Repeater {
        model: cup.state_ === "needs" ? [69, 103] : []
        Rectangle { required property int modelData; x: modelData; y: 94; width: 4; height: 4; radius: 2; color: "#ffffff" }
    }

    // A little hop when it needs you
    SequentialAnimation on y {
        running: cup.state_ === "needs"; loops: Animation.Infinite
        NumberAnimation { to: -8; duration: 220; easing.type: Easing.OutQuad }
        NumberAnimation { to: 0; duration: 260; easing.type: Easing.OutBounce }
        PauseAnimation { duration: 1400 }
    }
}
