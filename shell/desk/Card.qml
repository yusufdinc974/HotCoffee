import QtQuick
import qs.services

// A roomy rounded card. Set `clickable` and it lifts a little under the pointer.
Rectangle {
    id: card
    default property alias content: inner.data
    property string title: ""
    property int padding: 24
    property bool clickable: false
    property color tint: Theme.accent
    readonly property bool hovered: hover.hovered
    signal pressed(point at)

    radius: 24
    color: Theme.panel
    border.width: clickable && hover.hovered ? 2 : 1
    border.color: clickable && hover.hovered ? tint : Theme.outline
    scale: clickable && hover.hovered ? 1.012 : 1
    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
    Behavior on border.color { ColorAnimation { duration: 160 } }

    Text {
        id: heading
        visible: card.title !== ""
        x: card.padding; y: card.padding - 4
        text: card.title
        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
        color: Theme.muted
    }
    Item {
        id: inner
        anchors.fill: parent
        anchors.margins: card.padding
        anchors.topMargin: card.padding + (heading.visible ? 26 : 0)
    }
    HoverHandler { id: hover; cursorShape: card.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor }
    TapHandler { enabled: card.clickable; onTapped: point => card.pressed(point.position) }
}
