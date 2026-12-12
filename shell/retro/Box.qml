import QtQuick
import qs.services

// The retro building block: a flat fill, an ink outline and a hard shadow
// that falls down and to the right. No rounding, no blur.
Item {
    id: box
    property color fill: Theme.paper
    property color outlineColor: Theme.ink
    property int outline: Theme.line
    property int drop: Theme.drop          // 0: no shadow
    default property alias content: face.data

    Rectangle {
        visible: box.drop > 0
        x: box.drop; y: box.drop
        width: box.width; height: box.height
        color: Theme.shadow
    }
    Rectangle {
        id: face
        anchors.fill: parent
        color: box.fill
        border.width: box.outline
        border.color: box.outlineColor
    }
}
