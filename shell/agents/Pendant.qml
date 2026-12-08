import QtQuick
import QtQuick.Shapes
import qs.services

// A lamp hanging over a seat. Its light takes the agent's state colour.
Item {
    id: lamp
    property color tint: Theme.accent
    property real drop: 120          // how far down the shade hangs
    property real reach: 420         // how far the light falls
    width: 120

    Rectangle { x: 59; y: 0; width: 2; height: lamp.drop; color: Theme.alpha(Theme.text, 0.35) }
    Shape {   // the pool of light
        x: -140; y: lamp.drop + 14; width: 400; height: lamp.reach
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: 200; centerY: 0; focalX: 200; focalY: 0; centerRadius: lamp.reach
                GradientStop { position: 0; color: Theme.alpha(lamp.tint, 0.34) }
                GradientStop { position: 0.5; color: Theme.alpha(lamp.tint, 0.10) }
                GradientStop { position: 1; color: Theme.alpha(lamp.tint, 0) }
            }
            PathSvg { path: "M168 0L232 0L400 " + lamp.reach + "L0 " + lamp.reach + "z" }
        }
    }
    Shape {   // the shade
        x: 0; y: lamp.drop; width: 120; height: 50
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                x1: 20; y1: 0; x2: 100; y2: 0
                GradientStop { position: 0; color: Theme.mix(Theme.surface, Theme.text, 0.30) }
                GradientStop { position: 1; color: Theme.mix(Theme.surface, Theme.text, 0.12) }
            }
            PathSvg { path: "M52 0h16q6 0 9 5l19 30q3 5-3 5H27q-6 0-3-5l19-30q3-5 9-5z" }
        }
        ShapePath {   // the bulb
            strokeColor: "transparent"; fillColor: Qt.lighter(lamp.tint, 1.3)
            PathSvg { path: "M46 40a14 10 0 0 0 28 0z" }
        }
    }
}
