import QtQuick
import QtQuick.Shapes
import qs.services

// A potted plant for the end of the counter.
Shape {
    id: plant
    width: 120; height: 170
    preferredRendererType: Shape.CurveRenderer
    readonly property color leaf: Theme.mix(Theme.done, Theme.bg, 0.25)
    readonly property color leafLight: Theme.mix(Theme.done, Theme.text, 0.15)
    ShapePath { fillColor: Qt.rgba(0, 0, 0, 0.2); strokeColor: "transparent"; PathSvg { path: "M18 163a42 6 0 1 0 84 0a42 6 0 1 0-84 0z" } }
    ShapePath { fillColor: plant.leaf; strokeColor: "transparent"; PathSvg { path: "M60 112C40 96 24 70 30 34C52 52 62 80 60 112z" } }
    ShapePath { fillColor: plant.leafLight; strokeColor: "transparent"; PathSvg { path: "M60 112C58 80 66 40 84 12C96 46 86 88 60 112z" } }
    ShapePath { fillColor: plant.leaf; strokeColor: "transparent"; PathSvg { path: "M60 114C70 92 88 76 112 70C108 96 88 112 60 114z" } }
    ShapePath { fillColor: plant.leafLight; strokeColor: "transparent"; PathSvg { path: "M60 114C48 100 30 92 8 94C18 110 38 118 60 114z" } }
    ShapePath {
        strokeColor: "transparent"
        fillGradient: LinearGradient {
            x1: 28; y1: 0; x2: 92; y2: 0
            GradientStop { position: 0; color: Theme.mix(Theme.needs, Theme.surface, 0.35) }
            GradientStop { position: 1; color: Theme.mix(Theme.needs, Theme.bg, 0.45) }
        }
        PathSvg { path: "M26 108h68l-8 50q-1 6-7 6H41q-6 0-7-6z" }
    }
    ShapePath { fillColor: Theme.mix(Theme.needs, Theme.surface, 0.5); strokeColor: "transparent"; PathSvg { path: "M22 104h76v10H22z" } }
}
