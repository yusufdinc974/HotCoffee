import QtQuick
import QtQuick.Shapes
import qs.services

// An agent as a coffee cup on its saucer. Steam while it works, a ringing
// bell when it needs you, a latte heart when it is done, asleep when idle.
Item {
    id: cup
    property string state_: "idle"
    property color tint: Agents.colorOf(state_)          // who it is
    readonly property color mood: Agents.colorOf(state_)  // how it is doing
    readonly property color light: Qt.lighter(tint, 1.18)
    readonly property color shade: Qt.darker(tint, 1.22)
    readonly property color ink: Theme.dark ? Theme.bg : Theme.text
    readonly property bool upset: state_ === "error" || state_ === "lost"
    width: 200; height: 200

    function oval(cx, cy, rx, ry) {
        return "M" + (cx - rx) + " " + cy + "a" + rx + " " + ry + " 0 1 0 " + (2 * rx) + " 0a" + rx + " " + ry + " 0 1 0 " + (-2 * rx) + " 0z"
    }

    // Steam
    Item {
        anchors.fill: parent
        opacity: cup.state_ === "working" ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 400 } }
        Repeater {
            model: [76, 100, 124]
            Shape {
                id: wisp
                required property int modelData
                required property int index
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: 6; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    strokeColor: Theme.alpha(Theme.text, 0.55)
                    PathSvg { path: "M" + wisp.modelData + " 50c-13-11 13-19 0-30s9-16 2-22" }
                }
                SequentialAnimation on y {
                    running: cup.state_ === "working"; loops: Animation.Infinite
                    PauseAnimation { duration: wisp.index * 300 }
                    NumberAnimation { from: 6; to: -8; duration: 1700; easing.type: Easing.InOutSine }
                    NumberAnimation { from: -8; to: 6; duration: 1700; easing.type: Easing.InOutSine }
                }
                SequentialAnimation on opacity {
                    running: cup.state_ === "working"; loops: Animation.Infinite
                    PauseAnimation { duration: wisp.index * 300 }
                    NumberAnimation { from: 1; to: 0.35; duration: 1700 }
                    NumberAnimation { from: 0.35; to: 1; duration: 1700 }
                }
            }
        }
    }

    Zzz { x: 138; y: 2; visible: cup.state_ === "idle" }
    Sparkle { x: 26; y: 30; tint: cup.light; visible: cup.state_ === "done" }
    Sparkle { x: 158; y: 14; width: 26; height: 26; tint: cup.light; delay: 400; visible: cup.state_ === "done" }
    Sparkle { x: 176; y: 52; width: 14; height: 14; tint: cup.light; delay: 800; visible: cup.state_ === "done" }

    // Bell
    Shape {
        x: 142; y: 0; width: 44; height: 56
        visible: cup.state_ === "needs"
        preferredRendererType: Shape.CurveRenderer
        transformOrigin: Item.Top
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: 44; y2: 0
                GradientStop { position: 0; color: Qt.lighter(cup.mood, 1.18) }
                GradientStop { position: 1; color: Qt.darker(cup.mood, 1.22) }
            }
            PathSvg { path: "M22 6a17 17 0 0 1 17 17v12l6 8H-1l6-8V23A17 17 0 0 1 22 6z" }
        }
        ShapePath { fillColor: Qt.darker(cup.mood, 1.22); strokeColor: "transparent"; PathSvg { path: cup.oval(22, 48, 6, 6) } }
        ShapePath { fillColor: Qt.lighter(cup.mood, 1.18); strokeColor: "transparent"; PathSvg { path: cup.oval(22, 5, 4, 4) } }
        SequentialAnimation on rotation {
            running: cup.state_ === "needs"; loops: Animation.Infinite
            NumberAnimation { to: 18; duration: 110 } NumberAnimation { to: -18; duration: 220 }
            NumberAnimation { to: 11; duration: 180 } NumberAnimation { to: 0; duration: 110 }
            PauseAnimation { duration: 900 }
        }
    }

    // Shadow and saucer (they stay put while the cup hops)
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath { fillColor: Qt.rgba(0, 0, 0, 0.22); strokeColor: "transparent"; PathSvg { path: cup.oval(100, 187, 84, 9) } }
        ShapePath { fillColor: cup.shade; strokeColor: "transparent"; PathSvg { path: cup.oval(100, 180, 80, 12) } }
        ShapePath { fillColor: cup.light; strokeColor: "transparent"; PathSvg { path: cup.oval(100, 177, 80, 11) } }
        ShapePath { fillColor: cup.tint; strokeColor: "transparent"; PathSvg { path: cup.oval(100, 177, 56, 7) } }
    }

    Item {
        id: body
        width: parent.width; height: parent.height

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            // handle
            ShapePath {
                fillColor: "transparent"; strokeColor: cup.shade; strokeWidth: 13; capStyle: ShapePath.RoundCap
                PathSvg { path: "M158 92h8a21 21 0 0 1 0 42h-12" }
            }
            // body
            ShapePath {
                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: 40; y1: 70; x2: 160; y2: 150
                    GradientStop { position: 0; color: cup.light }
                    GradientStop { position: 0.55; color: cup.tint }
                    GradientStop { position: 1; color: cup.shade }
                }
                PathSvg { path: "M40 70h120v48a56 56 0 0 1-56 56h-8a56 56 0 0 1-56-56z" }
            }
            // a soft highlight down the left side
            ShapePath {
                fillColor: "transparent"; strokeColor: Qt.rgba(1, 1, 1, 0.32); strokeWidth: 7; capStyle: ShapePath.RoundCap
                PathSvg { path: "M54 96v22q0 20 13 32" }
            }
            // rim and coffee
            ShapePath { fillColor: Qt.lighter(cup.tint, 1.35); strokeColor: "transparent"; PathSvg { path: cup.oval(100, 70, 60, 13) } }
            ShapePath {
                strokeColor: "transparent"
                fillColor: cup.state_ === "done" ? "#c08a55" : "#4a2c1c"
                PathSvg { path: cup.oval(100, 71, 52, 9.5) }
            }
            ShapePath {   // crema ring, or a shine on black coffee
                fillColor: "transparent"; strokeWidth: 2.5; capStyle: ShapePath.RoundCap
                strokeColor: cup.state_ === "done" ? "#e6c79c" : "#7a4a2c"
                PathSvg { path: "M62 70q10 -6 30 -7" }
            }
        }
        // latte art: a heart
        Shape {
            anchors.fill: parent
            visible: cup.state_ === "done"
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "#fff3df"; strokeColor: "transparent"
                PathSvg { path: "M100 78c-12-4-19-7-19-10a7 3.4 0 0 1 19-1.2a7 3.4 0 0 1 19 1.2c0 3-7 6-19 10z" }
            }
        }

        // Cheeks
        Repeater {
            model: [62, 124]
            Rectangle {
                required property int modelData
                x: modelData; y: 124; width: 15; height: 10; radius: 5
                color: Qt.rgba(1, 0.35, 0.5, cup.state_ === "idle" ? 0.18 : 0.4)
            }
        }

        // Face
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {   // eyes
                strokeColor: cup.ink; strokeWidth: 5; capStyle: ShapePath.RoundCap
                fillColor: cup.state_ === "working" || cup.state_ === "needs" ? cup.ink : "transparent"
                PathSvg {
                    path: cup.state_ === "working" ? cup.oval(80, 114, 4, 5) + cup.oval(120, 114, 4, 5)
                        : cup.state_ === "needs"   ? cup.oval(80, 112, 7, 8) + cup.oval(120, 112, 7, 8)
                        : cup.state_ === "done"    ? "M71 116q9-11 18 0M111 116q9-11 18 0"
                        : cup.upset                ? "M72 108l14 14M86 108l-14 14M114 108l14 14M128 108l-14 14"
                        :                            "M71 114q9 7 18 0M111 114q9 7 18 0"
                }
            }
            ShapePath {   // mouth
                strokeColor: cup.ink; strokeWidth: 5; capStyle: ShapePath.RoundCap
                fillColor: cup.state_ === "needs" || cup.state_ === "done" ? cup.ink : "transparent"
                PathSvg {
                    path: cup.state_ === "working" ? "M90 130q10 8 20 0"
                        : cup.state_ === "needs"   ? cup.oval(100, 136, 5, 6)
                        : cup.state_ === "done"    ? "M88 128q12 16 24 0z"
                        : cup.upset                ? "M86 138q7-7 14 0t14 0"
                        :                            "M95 134h10"
                }
            }
        }
        // Shine in the eyes
        Repeater {
            model: cup.state_ === "needs" ? [81, 121] : cup.state_ === "working" ? [80, 120] : []
            Rectangle {
                required property int modelData
                x: modelData; y: cup.state_ === "needs" ? 106 : 110
                width: cup.state_ === "needs" ? 5 : 3; height: width; radius: width / 2; color: "#ffffff"
            }
        }

        // A little hop when it needs you, a gentle sway while it works
        SequentialAnimation on y {
            running: cup.state_ === "needs"; loops: Animation.Infinite; alwaysRunToEnd: true
            NumberAnimation { to: -9; duration: 220; easing.type: Easing.OutQuad }
            NumberAnimation { to: 0; duration: 280; easing.type: Easing.OutBounce }
            PauseAnimation { duration: 1400 }
        }
    }
}
