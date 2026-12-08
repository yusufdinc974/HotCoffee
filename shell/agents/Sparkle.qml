import QtQuick
import QtQuick.Shapes

// A four-point star that twinkles.
Shape {
    id: star
    property color tint: "white"
    property int delay: 0
    width: 20; height: 20
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        fillColor: star.tint; strokeColor: "transparent"
        PathSvg { path: "M10 0Q10 10 20 10Q10 10 10 20Q10 10 0 10Q10 10 10 0z" }
    }
    SequentialAnimation on scale {
        running: star.visible; loops: Animation.Infinite
        PauseAnimation { duration: star.delay }
        NumberAnimation { from: 0.4; to: 1.1; duration: 700; easing.type: Easing.InOutSine }
        NumberAnimation { from: 1.1; to: 0.4; duration: 700; easing.type: Easing.InOutSine }
    }
}
